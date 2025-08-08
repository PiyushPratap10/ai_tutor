import os
import uuid
import asyncio
from pathlib import Path
from typing import Optional, Union
import aiofiles

from fastapi import UploadFile
from src.db.models import SessionFile, AIModelType

# This file extracts text server-side and returns a string suitable to include
# in model prompts. This ensures the AI actually "has the file content".

class FileProcessor:
    def __init__(self, upload_dir: str = "uploads", max_chars: int = 15000):
        self.upload_dir = Path(upload_dir)
        self.upload_dir.mkdir(parents=True, exist_ok=True)
        # Maximum chars to include in prompts to avoid extremely large payloads
        self.max_chars = max_chars

    async def process_upload(
        self,
        file: UploadFile,
        session_id,
        db_session
    ) -> SessionFile:
        """Save uploaded file and create database record (async file write)."""
        file_ext = file.filename.split('.')[-1] if "." in file.filename else "bin"
        filename = f"{uuid.uuid4()}.{file_ext}"
        file_path = self.upload_dir / filename

        # Write file asynchronously
        async with aiofiles.open(file_path, "wb") as f:
            content = await file.read()
            await f.write(content)

        file_record = SessionFile(
            session_id=session_id,
            original_name=file.filename,
            storage_path=str(file_path),
            file_size=len(content),
            content_type=file.content_type
        )

        db_session.add(file_record)
        await db_session.commit()
        await db_session.refresh(file_record)
        return file_record

    async def prepare_for_ai(
        self,
        file_record: SessionFile,
        model_type: Union[str, AIModelType],
        client=None
    ) -> str:
        """
        Prepare file for AI: return extracted text (string) to be embedded in prompt.
        This avoids relying on provider-side file ingestion and ensures the model receives content.
        """
        file_path = file_record.storage_path
        # Try standard text extraction
        text = await self._extract_text_from_pdf(file_path)
        if text and text.strip():
            return self._truncate(text)

        # If no text extracted, attempt OCR fallback (optional)
        ocr_text = await self._ocr_pdf(file_path)
        if ocr_text and ocr_text.strip():
            return self._truncate(ocr_text)

        # As a last resort, return a readable fallback string (so prompt still has some context)
        return f"[File provided: {file_record.original_name}]"

    async def _extract_text_from_pdf(self, path: str) -> str:
        """Extract text from a PDF using pypdf. Runs in thread to avoid blocking."""
        def _read_pdf_sync(p):
            try:
                from pypdf import PdfReader
            except Exception:
                # pypdf not installed
                return ""

            try:
                reader = PdfReader(p)
                pages_text = []
                for page in reader.pages:
                    txt = page.extract_text()
                    if txt:
                        pages_text.append(txt)
                return "\n\n".join(pages_text)
            except Exception:
                return ""

        return await asyncio.to_thread(_read_pdf_sync, str(path))

    async def _ocr_pdf(self, path: str) -> str:
        """
        OCR fallback: convert pages to images (pdf2image) and run pytesseract.
        This is optional and requires external dependencies and binaries.
        """
        try:
            from pdf2image import convert_from_path
            import pytesseract
        except Exception:
            return ""

        def _do_ocr(p):
            try:
                # convert pages to PIL images
                images = convert_from_path(p, dpi=200)
                text_parts = []
                for img in images:
                    # pytesseract will extract text from the given PIL image
                    page_text = pytesseract.image_to_string(img)
                    if page_text:
                        text_parts.append(page_text)
                return "\n\n".join(text_parts)
            except Exception:
                return ""

        return await asyncio.to_thread(_do_ocr, str(path))

    def _truncate(self, text: str) -> str:
        """Truncate text to max_chars but keep as much useful context as possible."""
        if not self.max_chars or len(text) <= self.max_chars:
            return text
        # Prefer keeping beginning + end for context (optional)
        head = text[: self.max_chars // 2]
        tail = text[- (self.max_chars // 2) :]
        return head + "\n\n[...truncated...]\n\n" + tail

    async def cleanup_temp_files(self, file_record: SessionFile):
        """Clean up temporary files after processing"""
        try:
            if os.path.exists(file_record.storage_path):
                os.remove(file_record.storage_path)
        except Exception as e:
            print(f"Error cleaning up file {file_record.storage_path}: {str(e)}")

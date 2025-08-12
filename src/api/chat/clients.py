from google import genai
from google.genai import Client as GeminiClient
from mistralai import Mistral as MistralClient
from typing import Union, Optional, Dict, Any
import logging
import traceback
import json


logger = logging.getLogger(__name__)

class AIClientFactory:
    """Factory for creating and managing AI model clients"""
    
    @staticmethod
    def get_ai_client(model_type: str, api_key: str) -> Union[GeminiClient, MistralClient]:
        """
        Initialize and return the appropriate AI client
        
        Args:
            model_type: Either 'gemini' or 'mistral' (case-insensitive)
            api_key: Valid API key for the respective service
            
        Returns:
            Initialized client instance
            
        Raises:
            ValueError: If invalid model type is provided
            RuntimeError: If client initialization fails
        """
        try:
            model_type = model_type.lower()
            if model_type == "gemini":
                return genai.Client(api_key=api_key)
            elif model_type == "mistral":
                return MistralClient(api_key=api_key)
            raise ValueError(f"Unsupported model type: {model_type}")
        except Exception as e:
            raise RuntimeError(f"Failed to initialize {model_type} client: {str(e)}")

class AIPromptEngine:
    """Handles model-specific prompt engineering and formatting"""
    
    @classmethod
    def get_system_prompt(cls, model_type: str, course_context: Optional[str] = None) -> str:
        """
        Generate the base system prompt for the AI tutor
        
        Args:
            model_type: Either 'gemini' or 'mistral'
            course_context: Optional course material context
            
        Returns:
            Formatted system prompt string
        """
        base_prompt = (
    "You are an expert AI tutor providing accurate, contextual responses.\n"
    "Rules for answering:\n"
    "1. If the question is covered in the provided course material, base your answer strictly on it.\n"
    "   - Verify facts against the material before answering.\n"
    "   - If the material is vague, expand using your knowledge **but** clearly mark additions.\n"
    "2. If the question is NOT covered in the course material, answer using your own knowledge.\n"
    "   - Clearly mention that the answer is based on general knowledge, not the course.\n"
    "3. Always provide clear, structured explanations.\n"
    "4. Highlight key concepts.\n"
    "5. Use markdown formatting (``` for code, **bold** for important terms).\n\n"
    f"Course Context:\n{course_context or 'No specific context provided'}\n"
)
        
        if model_type == "gemini":
            return (
        f"{base_prompt}\n"
        "Response Format:\n"
        "- Start with a clear statement about whether the answer is based on course material or general knowledge.\n"
        "- Then provide the direct answer.\n"
        "- Follow with a detailed explanation.\n"
        "- Use markdown for structure.\n"
        "- Include examples when helpful."
            )
        else:  # Mistral
            return (
                f"{base_prompt}\n"
                "Response Format:\n"
                "1. [Concise Answer]\n"
                "2. [Detailed Explanation]\n"
                "3. [Key Takeaways]\n"
                "Use **bold** for definitions and *italics* for emphasis"
            )

    @classmethod
    def format_query(
        cls,
        model_type: str,
        user_query: str,
        file_context: Optional[str] = None
    ) -> Union[str, Dict[str, Any]]:
        """
        Format user query with optional file context for the AI model
        
        Args:
            model_type: Either 'gemini' or 'mistral'
            user_query: The user's question
            file_context: Extracted text from uploaded file
            
        Returns:
            Formatted query appropriate for the model type
        """
        context_str = f"\n\n[File Context]\n{file_context[:3000]}" if file_context else ""
        
        if model_type == "gemini":
            return {
                "role": "user",
                "parts": [
                    f"Question: {user_query}{context_str}\n\n"
                    "Please respond with:\n"
                    "1. Direct answer\n"
                    "2. Material references\n"
                    "3. Examples if applicable"
                ]
            }
        else:  # Mistral
            return {
                "role": "user",
                "content": [
                    {"type": "text", "text": f"Question: {user_query}{context_str}"},
                    {"type": "text", "text": "Structure your response with clear sections"}
                ]
            }

class AIResponseHandler:
    """Handles processing and validation of AI responses"""

    @staticmethod
    def _try_extract_text(obj) -> str:
        """Heuristics to pull text out of different SDK response shapes."""
        try:
            # If simple string
            if isinstance(obj, str):
                return obj

            # Common google-genai Python SDK response: has .text
            if hasattr(obj, "text"):
                t = getattr(obj, "text")
                if t:
                    return str(t)

            # Possible alias
            if hasattr(obj, "output_text"):
                t = getattr(obj, "output_text")
                if t:
                    return str(t)

            # outputs / output -> list/dict shapes
            if hasattr(obj, "outputs") and obj.outputs:
                # join any 'content' fields or text-like items
                parts = []
                for o in obj.outputs:
                    if isinstance(o, dict):
                        # some SDKs return {'content': [{'type':'text','text':'...'}]}
                        if "content" in o and isinstance(o["content"], list):
                            for c in o["content"]:
                                if isinstance(c, dict) and c.get("text"):
                                    parts.append(c.get("text"))
                                elif isinstance(c, str):
                                    parts.append(c)
                        else:
                            parts.append(str(o))
                    else:
                        parts.append(str(o))
                return "\n".join(parts).strip()

            # generative-style structures
            if hasattr(obj, "generations") and obj.generations:
                try:
                    gens = obj.generations
                    if isinstance(gens, list):
                        return " ".join([getattr(g, "text", str(g)) for g in gens if g]).strip()
                except Exception:
                    pass

            # For Mistral-like clients: choices -> .message or .text
            if hasattr(obj, "choices") and obj.choices:
                choice = obj.choices[0]
                # try choice.message.content or choice.message or choice.text
                if hasattr(choice, "message"):
                    msg = choice.message
                    if hasattr(msg, "content"):
                        return getattr(msg, "content") or str(msg)
                    if hasattr(msg, "text"):
                        return getattr(msg, "text") or str(msg)
                    return str(msg)
                if hasattr(choice, "text"):
                    return getattr(choice, "text") or str(choice)
                return str(choice)

            # Generic dict/list fallback
            if isinstance(obj, dict):
                # Try find likely text keys
                for k in ("text", "output", "content", "message", "result"):
                    if k in obj and obj[k]:
                        if isinstance(obj[k], str):
                            return obj[k]
                        else:
                            return str(obj[k])
                # try simple JSON dump if nothing obvious
                return json.dumps(obj)

            if isinstance(obj, (list, tuple)):
                return "\n".join([AIResponseHandler._try_extract_text(x) for x in obj if x])

            # fallback to string representation
            return str(obj) or ""
        except Exception:
            # return empty to indicate failure to find a textual result
            logger.debug("Exception during extraction:\n%s", traceback.format_exc())
            return ""

    @staticmethod
    def process_response(model_type: str, response: object, expected_min_length: int = 3) -> str:
        """
        Validate and process AI response

        - Handles multiple SDK response shapes.
        - Logs the raw response when empty/invalid so it's easy to copy for debugging.
        """
        try:
            response_text = AIResponseHandler._try_extract_text(response)
            response_text = (response_text or "").strip()
        except Exception as e:
            logger.exception("Error while extracting text from AI response: %s", e)
            raise ValueError("Invalid AI response format")

        if not response_text:
            # Log the whole response for debugging (so you can copy it from server logs)
            logger.warning("Empty AI response -- raw object: %r", response)
            # Also include formatted trace if available
            try:
                logger.debug("Full response repr:\n%s", repr(response))
            except Exception:
                pass
            raise ValueError("Response empty")

        # If the response is short but non-empty, accept it (only warn)
        if len(response_text) < expected_min_length:
            logger.info("AI response shorter than expected (%d chars): %s", len(response_text), response_text)

        return response_text

# Convenience function for direct client access
def get_ai_client(model_type: str, api_key: str) -> Union[GeminiClient, MistralClient]:
    """Public interface for getting AI clients"""
    return AIClientFactory.get_ai_client(model_type, api_key)
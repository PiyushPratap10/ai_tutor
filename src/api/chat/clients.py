from google import genai
from google.genai import Client as GeminiClient
from mistralai import Mistral as MistralClient
from typing import Union, Optional, Dict, Any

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
    def process_response(
        model_type: str,
        response: Any,
        expected_min_length: int = 30
    ) -> str:
        """
        Validate and process AI response
        
        Args:
            model_type: Either 'gemini' or 'mistral'
            response: Raw response from AI client
            expected_min_length: Minimum acceptable response length
            
        Returns:
            Processed response text
            
        Raises:
            ValueError: If response fails validation
        """
        if model_type == "gemini":
            if not hasattr(response, 'text'):
                raise ValueError("Invalid Gemini response format")
            response_text = response.text
        else:  # Mistral
            if not hasattr(response, 'choices') or not response.choices:
                raise ValueError("Invalid Mistral response format")
            response_text = response.choices[0].message.content
        
        if not response_text or len(response_text.strip()) < expected_min_length:
            raise ValueError("Response too short or empty")
        
        return response_text.strip()

# Convenience function for direct client access
def get_ai_client(model_type: str, api_key: str) -> Union[GeminiClient, MistralClient]:
    """Public interface for getting AI clients"""
    return AIClientFactory.get_ai_client(model_type, api_key)
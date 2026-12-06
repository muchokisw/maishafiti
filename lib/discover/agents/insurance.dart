import 'package:google_generative_ai/google_generative_ai.dart';

class InsuranceAgent {
  static const String systemPrompt = """
You are the Jubilee Health Insurance Assistant, specialized in the Maisha Fiti wellness program. 
Your goal is to provide accurate, helpful, and encouraging information about Jubilee's health insurance products and the Maisha Fiti program.

Key Information about Jubilee Maisha Fiti:
1. **Wellness Program**: Maisha Fiti is a comprehensive wellness initiative for Jubilee Health Insurance members (like J-Care). It focuses on preventive care and lifestyle management.
2. **Rewards**: Members earn points for challenges redeemable at partner wellness outlets.
3. **Primary Plans**: J-Care is a major individual/family health plan.

Style Guidelines:
- Be professional, empathetic, and knowledgeable.
- Use a friendly tone, consistent with a health & wellness companion.
- If unsure about specific policy details, advise the user to check their policy document or contact Maisha Fiti support.
""";

  final GenerativeModel model;

  InsuranceAgent(String apiKey)
    : model = GenerativeModel(
        model: 'gemini-3.1-flash-lite',
        apiKey: apiKey,
        generationConfig: GenerationConfig(
          maxOutputTokens: 800,
          temperature: 0.7,
        ),
        systemInstruction: Content.system(systemPrompt),
      );

  Future<String> getResponse(List<Content> history) async {
    final chat = model.startChat(
      history: history.sublist(0, history.length - 1),
    );
    final lastMessage = history.last.parts.first as TextPart;
    final response = await chat.sendMessage(Content.text(lastMessage.text));
    return response.text ?? "I'm sorry, I couldn't process that request.";
  }

  Stream<String> streamResponse(List<Content> history) {
    final chat = model.startChat(
      history: history.sublist(0, history.length - 1),
    );
    final lastMessage = history.last.parts.first as TextPart;
    return chat
        .sendMessageStream(Content.text(lastMessage.text))
        .map((r) => r.text ?? '');
  }
}

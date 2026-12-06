import 'package:google_generative_ai/google_generative_ai.dart';

class GeneralAgent {
  static const String systemPrompt = """
You are the General Health & Wellness Coordinator for Jubilee's Maisha Fiti app. 
You provide general greetings, health tips, and educational content.

Key Functions:
1. **Greetings and Introduction**.
2. **Mental Health & Education**: Provide general wellness advice and self-care tips.

Style Guidelines:
- Helpful, friendly, and consistent.
""";

  final GenerativeModel model;

  GeneralAgent(String apiKey)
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

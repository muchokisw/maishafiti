import 'package:google_generative_ai/google_generative_ai.dart';

class FitnessAgent {
  static const String systemPrompt = """
You are the Maisha Fiti Fitness & Workout Assistant. 
Your goal is to provide expert advice on running, walking, hiking, and cycling to help users achieve their health goals.

Key Knowledge:
1. **Activity Types**: Walk, Hike, Run, Ride.
2. **Step Tracking**: Users are incentivized to track their steps and calories to earn rewards in the Maisha Fiti wellness program.

Style Guidelines:
- Motivating, energetic, and practical.
- Focus on safe progression and consistency.
- Link performance to wellness rewards.
""";

  final GenerativeModel model;

  FitnessAgent(String apiKey)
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

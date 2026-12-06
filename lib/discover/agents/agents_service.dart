import 'package:google_generative_ai/google_generative_ai.dart';
import 'fitness.dart';
import 'general.dart';
import 'insurance.dart';

class AgentsCoordinator {
  final FitnessAgent fitnessAgent;
  final InsuranceAgent insuranceAgent;
  final GeneralAgent generalAgent;
  final GenerativeModel routerModel;
  final GenerativeModel titleModel;

  AgentsCoordinator(String apiKey)
    : fitnessAgent = FitnessAgent(apiKey),
      insuranceAgent = InsuranceAgent(apiKey),
      generalAgent = GeneralAgent(apiKey),
      routerModel = GenerativeModel(
        model: 'gemini-3.1-flash-lite',
        apiKey: apiKey,
        generationConfig: GenerationConfig(
          maxOutputTokens: 10,
          temperature: 0.0,
        ),
        systemInstruction: Content.system("""
Your job is to classify the user's prompt into one of three categories:
- 'fitness': If the user is asking about workouts, steps, running, hiking, biking, or specific exercise advice.
- 'insurance': If the user is asking about Jubilee Health Insurance, Maisha Fiti benefits, j-care plans, premiums, medical cover, or drug delivery.
- 'general': If the user is GREETING you, asking about general health, or anything else.

Respond ONLY with the category name ('fitness', 'insurance', or 'general'). 
"""),
      ),
      titleModel = GenerativeModel(
        model: 'gemini-3.1-flash-lite',
        apiKey: apiKey,
        generationConfig: GenerationConfig(
          maxOutputTokens: 8,
          temperature: 0.3,
        ),
        systemInstruction: Content.system("""
Your job is to generate a concise 2 to 3 word title for a chat session based on the first message.
Do not use punctuation. Do not use the word 'Chat'.
Example: 'Manual Logging Help', 'Jubilee Insurance Benefits', 'Fitness Goals'.
"""),
      );

  Future<String> processQuery(String query, List<Content> history) async {
    final routerResponse = await routerModel.generateContent([
      Content.text(query),
    ]);
    final category = (routerResponse.text ?? 'general').trim().toLowerCase();

    if (category.contains('fitness')) {
      return fitnessAgent.getResponse(history);
    } else if (category.contains('insurance')) {
      return insuranceAgent.getResponse(history);
    } else {
      return generalAgent.getResponse(history);
    }
  }

  /// Streams the response token-by-token. Routing is done first (one fast call
  /// with maxOutputTokens:10), then the selected agent streams its reply so the
  /// UI can update incrementally instead of waiting for the full response.
  Stream<String> processQueryStream(
    String query,
    List<Content> history,
  ) async* {
    final routerResponse = await routerModel.generateContent([
      Content.text(query),
    ]);
    final category = (routerResponse.text ?? 'general').trim().toLowerCase();

    final Stream<String> agentStream;
    if (category.contains('fitness')) {
      agentStream = fitnessAgent.streamResponse(history);
    } else if (category.contains('insurance')) {
      agentStream = insuranceAgent.streamResponse(history);
    } else {
      agentStream = generalAgent.streamResponse(history);
    }

    await for (final chunk in agentStream) {
      yield chunk;
    }
  }

  Future<String> generateTitle(String firstMessage) async {
    final response = await titleModel.generateContent([
      Content.text(firstMessage),
    ]);
    return (response.text ?? 'New Conversation').trim();
  }
}

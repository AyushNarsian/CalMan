import 'package:flutter/material.dart';
import 'package:google_generative_ai/google_generative_ai.dart';
import 'db_helper.dart';
import 'app_theme.dart';

class ChatScreen extends StatefulWidget {
  final String apiKey;

  const ChatScreen({super.key, required this.apiKey});

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final TextEditingController _msgController = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final List<_ChatMessage> _messages = [];
  bool _isTyping = false;
  late GenerativeModel _model;
  ChatSession? _chat;

  @override
  void initState() {
    super.initState();
    _model =
        GenerativeModel(model: 'gemini-2.5-flash', apiKey: widget.apiKey);
    _initChat();
  }

  Future<void> _initChat() async {
    String dateStr = DateTime.now().toIso8601String().split('T')[0];
    final logs = await DatabaseHelper.instance.getLogsByDate(dateStr);

    int cals = 0, prot = 0, carbs = 0, fat = 0;
    List<String> foods = [];
    for (var log in logs) {
      cals += (log['calories'] as int);
      prot += (log['protein'] as int);
      carbs += (log['carbs'] as int);
      fat += (log['fat'] as int);
      foods.add("${log['foodName']} (${log['calories']} kcal)");
    }

    String systemContext = """
You are CalMan AI, a friendly and knowledgeable nutrition coach inside a calorie tracking app.

USER'S TODAY DATA:
- Date: $dateStr
- Total Calories: $cals kcal
- Protein: ${prot}g | Carbs: ${carbs}g | Fat: ${fat}g
- Foods logged: ${foods.isEmpty ? 'None yet' : foods.join(', ')}

RULES:
1. Give personalized advice based on the user's actual data above.
2. Be concise but helpful. Use bullet points when listing foods.
3. Consider Indian food options when suggesting meals.
4. If asked for recipes, give quick practical ones.
5. Always be encouraging and supportive.
6. Format responses clearly with sections if needed.
""";

    _chat = _model.startChat(history: [
      Content.text(systemContext),
      Content.model([
        TextPart(
            "Hey! I'm your CalMan AI coach 🥗\n\nI can see your nutrition data for today. Ask me anything — meal suggestions, recipes, or nutrition advice!")
      ]),
    ]);

    setState(() {
      _messages.add(_ChatMessage(
        text:
            "Hey! I'm your CalMan AI coach 🥗\n\nI can see your nutrition data for today. Ask me anything — meal suggestions, recipes, or nutrition advice!",
        isUser: false,
      ));
    });
  }

  Future<void> _sendMessage() async {
    String text = _msgController.text.trim();
    if (text.isEmpty || _chat == null) return;

    setState(() {
      _messages.add(_ChatMessage(text: text, isUser: true));
      _isTyping = true;
    });
    _msgController.clear();
    _scrollToBottom();

    try {
      final response = await _chat!.sendMessage(Content.text(text));
      String reply = response.text ?? "Sorry, I couldn't process that.";

      setState(() {
        _messages.add(_ChatMessage(text: reply, isUser: false));
        _isTyping = false;
      });
      _scrollToBottom();
    } catch (e) {
      setState(() {
        _messages.add(
            _ChatMessage(text: "Error: Could not get response.", isUser: false));
        _isTyping = false;
      });
    }
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 100), () {
      if (_scrollController.hasClients) {
        _scrollController.animateTo(
          _scrollController.position.maxScrollExtent,
          duration: const Duration(milliseconds: 300),
          curve: Curves.easeOut,
        );
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppTheme.bg,
      appBar: AppBar(
        title: const Text("AI Nutrition Coach"),
        automaticallyImplyLeading: false,
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: AppTheme.neonGreen),
            tooltip: "Reset Chat",
            onPressed: () {
              setState(() => _messages.clear());
              _initChat();
            },
          ),
        ],
      ),
      body: Column(
        children: [
          // Quick Prompts
          SizedBox(
            height: 45,
            child: ListView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              children: [
                _quickPrompt("What should I eat for dinner?"),
                _quickPrompt("High protein snack ideas"),
                _quickPrompt("Am I on track today?"),
                _quickPrompt("Low calorie recipe"),
              ],
            ),
          ),
          const Divider(color: AppTheme.divider, height: 1),

          // Chat Messages
          Expanded(
            child: ListView.builder(
              controller: _scrollController,
              padding: const EdgeInsets.all(16),
              itemCount: _messages.length + (_isTyping ? 1 : 0),
              itemBuilder: (ctx, index) {
                if (index == _messages.length && _isTyping) {
                  return _buildTypingIndicator();
                }
                return _buildMessageBubble(_messages[index]);
              },
            ),
          ),

          // Input Bar
          Container(
            padding: const EdgeInsets.all(12),
            decoration: const BoxDecoration(
              color: AppTheme.surface,
              border: Border(top: BorderSide(color: AppTheme.divider)),
            ),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _msgController,
                    style: const TextStyle(color: Colors.white),
                    decoration: InputDecoration(
                      hintText: "Ask me anything about nutrition...",
                      hintStyle:
                          const TextStyle(color: AppTheme.textSecondary),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(25),
                        borderSide:
                            const BorderSide(color: AppTheme.divider),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(25),
                        borderSide:
                            const BorderSide(color: AppTheme.divider),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(25),
                        borderSide:
                            const BorderSide(color: AppTheme.neonGreen),
                      ),
                      filled: true,
                      fillColor: AppTheme.card,
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 18, vertical: 10),
                    ),
                    onSubmitted: (_) => _sendMessage(),
                  ),
                ),
                const SizedBox(width: 8),
                Container(
                  decoration: const BoxDecoration(
                    color: AppTheme.neonGreen,
                    shape: BoxShape.circle,
                  ),
                  child: IconButton(
                    icon: const Icon(Icons.send, color: Colors.black, size: 20),
                    onPressed: _isTyping ? null : _sendMessage,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _quickPrompt(String text) {
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: ActionChip(
        label: Text(text,
            style:
                const TextStyle(fontSize: 12, color: AppTheme.neonGreen)),
        backgroundColor: AppTheme.card,
        side: const BorderSide(color: AppTheme.neonGreen, width: 0.5),
        onPressed: () {
          _msgController.text = text;
          _sendMessage();
        },
      ),
    );
  }

  Widget _buildMessageBubble(_ChatMessage msg) {
    return Align(
      alignment: msg.isUser ? Alignment.centerRight : Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        constraints: BoxConstraints(
            maxWidth: MediaQuery.of(context).size.width * 0.78),
        decoration: BoxDecoration(
          color: msg.isUser
              ? AppTheme.neonGreen.withOpacity(0.15)
              : AppTheme.card,
          borderRadius: BorderRadius.only(
            topLeft: const Radius.circular(16),
            topRight: const Radius.circular(16),
            bottomLeft: Radius.circular(msg.isUser ? 16 : 4),
            bottomRight: Radius.circular(msg.isUser ? 4 : 16),
          ),
          border: msg.isUser
              ? Border.all(color: AppTheme.neonGreen.withOpacity(0.3))
              : null,
        ),
        child: SelectableText(
          msg.text,
          style: TextStyle(
            color: msg.isUser ? AppTheme.neonGreen : Colors.white,
            fontSize: 14,
            height: 1.4,
          ),
        ),
      ),
    );
  }

  Widget _buildTypingIndicator() {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: AppTheme.card,
          borderRadius: BorderRadius.circular(16),
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: AppTheme.neonGreen)),
            SizedBox(width: 10),
            Text("Thinking...",
                style: TextStyle(color: AppTheme.textSecondary)),
          ],
        ),
      ),
    );
  }

  @override
  void dispose() {
    _msgController.dispose();
    _scrollController.dispose();
    super.dispose();
  }
}

class _ChatMessage {
  final String text;
  final bool isUser;
  _ChatMessage({required this.text, required this.isUser});
}

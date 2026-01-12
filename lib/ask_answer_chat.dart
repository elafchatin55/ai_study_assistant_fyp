import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import 'dart:io';
import 'package:flutter/services.dart';
import 'package:ai_study_assistant/utils/constants.dart';
import 'package:ai_study_assistant/services/firebase_service.dart';

class AskAnswerChatPage extends StatefulWidget {
  const AskAnswerChatPage({super.key});

  @override
  _AskAnswerChatPageState createState() => _AskAnswerChatPageState();
}

class _AskAnswerChatPageState extends State<AskAnswerChatPage> {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scrollController = ScrollController();
  final ImagePicker _imagePicker = ImagePicker();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  String? selectedSubject;
  PlatformFile? uploadedFile;
  File? _selectedImage;
  bool _isLoading = false;
  bool _isImagePickerAvailable = true;
  final Map<String, bool> _expandedSections = {};
  bool _isDisposed = false;

  List<List<Map<String, dynamic>>> allChats = [[]];
  List<DateTime> chatTimes = [DateTime.now()];
  List<String> chatSessionIds = [''];
  int currentChatIndex = 0;
  int? _editingMessageIndex;
  // Retry configuration
  static const int maxRetries = 3;
  static const Duration initialRetryDelay = Duration(seconds: 2);

  List<Map<String, dynamic>> get chatHistory {
    if (currentChatIndex < 0 || currentChatIndex >= allChats.length) {
      return [];
    }
    return allChats[currentChatIndex];
  }

  List<Map<String, String>> chats = [];

  static String get _geminiApiKey => Constants.geminiApiKey;
  static const String _geminiApiUrl = Constants.geminiApiUrl;

  @override
  void initState() {
    super.initState();
    _loadChatSessions();
    _controller.addListener(() {
      setState(() {});
    });
  }

  Future<String> _callGeminiApiWithRetry(
    Future<String> Function() apiCall, {
    int retryCount = 0,
  }) async {
    try {
      return await apiCall();
    } catch (e) {
      // Check if it's a rate limit error
      if (e.toString().contains('429') && retryCount < maxRetries) {
        // Calculate exponential backoff delay
        final delay = initialRetryDelay * (retryCount + 1);

        print(
          'Rate limit hit. Retrying in ${delay.inSeconds} seconds... (Attempt ${retryCount + 1}/$maxRetries)',
        );

        // Show user-friendly message
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(
              content: Text(
                'Rate limit reached. Retrying in ${delay.inSeconds}s...',
              ),
              duration: delay,
            ),
          );
        }

        await Future.delayed(delay);
        return _callGeminiApiWithRetry(apiCall, retryCount: retryCount + 1);
      }

      // If not a rate limit error or max retries reached, rethrow
      rethrow;
    }
  }

  Future<void> _loadChatSessions() async {
    try {
      final sessions = await FirebaseService().getChatSessions();

      if (sessions.isEmpty) {
        _createNewChat();
        return;
      }

      setState(() {
        chats = sessions
            .map<Map<String, String>>(
              (session) => {
                'title': session['title'] ?? 'Chat',
                'time': DateFormat('yyyy-MM-dd – kk:mm').format(
                  (session['created_at'] is DateTime)
                      ? session['created_at']
                      : DateTime.parse(session['created_at']),
                ),
                'id': session['id'].toString(),
              },
            )
            .toList();

        allChats = List.generate(sessions.length, (_) => []);
        List<DateTime> chatTimes = sessions
            .map<DateTime>(
              (s) => (s['created_at'] is DateTime)
                  ? s['created_at'] as DateTime
                  : DateTime.parse(s['created_at']),
            )
            .toList();
        chatSessionIds = sessions.map((s) => s['id'] as String).toList();
        currentChatIndex = 0;
      });

      if (chatSessionIds.isNotEmpty && chatSessionIds[0].isNotEmpty) {
        await _loadMessages(chatSessionIds[0], 0);
      }
    } catch (e) {
      print('Error loading chat sessions: $e');
      _createNewChat();
    }
  }

  Future<void> _loadMessages(String sessionId, int index) async {
    try {
      final messages = await FirebaseService().getMessages(sessionId);

      setState(() {
        allChats[index] = messages
            .map(
              (msg) => {
                "role": msg['role'] ?? '',
                "subject": msg['subject'] ?? '',
                "text": msg['text'] ?? '',
                "image": msg['has_image'] ?? false,
                "time": msg['time'] ?? '',
                "id": msg['id'] ?? '',
                // Include created_at if needed
                "created_at": msg['created_at']?.toString() ?? '',
              },
            )
            .toList();
      });

      print('Loaded ${messages.length} messages for session: $sessionId');
    } catch (e) {
      print('Error loading messages: $e');
    }
  }

  Future<void> _createNewChat() async {
    String time = DateFormat('yyyy-MM-dd – kk:mm').format(DateTime.now());
    String title = 'New Chat';

    try {
      final sessionId = await FirebaseService().createChatSession(title);

      setState(() {
        chats.add({'title': title, 'time': time, 'id': sessionId});
        allChats.add([]);
        chatTimes.add(DateTime.now());
        chatSessionIds.add(sessionId);
        currentChatIndex = chats.length - 1;
      });
    } catch (e) {
      print('Error creating chat session: $e');
      setState(() {
        chats.add({'title': title, 'time': time});
        allChats.add([]);
        chatTimes.add(DateTime.now());
        chatSessionIds.add('');
        currentChatIndex = chats.length - 1;
      });
    }
  }

  Future<void> _renameChat(int index) async {
    final TextEditingController renameController = TextEditingController(
      text: chats[index]['title']!,
    );

    await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Rename Chat"),
        content: TextField(
          controller: renameController,
          decoration: InputDecoration(
            hintText: "Enter new chat name",
            border: OutlineInputBorder(),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              if (renameController.text.trim().isNotEmpty) {
                final newTitle = renameController.text.trim();

                if (chatSessionIds[index].isNotEmpty) {
                  try {
                    await FirebaseService().updateChatSessionTitle(
                      chatSessionIds[index],
                      newTitle,
                    );
                  } catch (e) {
                    print('Error updating chat title: $e');
                  }
                }

                setState(() {
                  chats[index]['title'] = newTitle;
                });

                Navigator.pop(context);
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("Chat renamed successfully")),
                );
              }
            },
            child: Text("Save"),
          ),
        ],
      ),
    );
  }

  Future<void> _deleteChat(int index) async {
    final confirmed = await showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text("Delete Chat"),
        content: Text("Are you sure you want to delete this chat?"),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text("Delete"),
          ),
        ],
      ),
    );

    if (confirmed == true) {
      try {
        if (chatSessionIds[index].isNotEmpty) {
          await FirebaseService().deleteChatSession(chatSessionIds[index]);
        }

        setState(() {
          chats.removeAt(index);
          allChats.removeAt(index);
          chatTimes.removeAt(index);
          chatSessionIds.removeAt(index);

          if (chats.isEmpty) {
            _createNewChat();
          } else {
            currentChatIndex = currentChatIndex == index
                ? 0
                : currentChatIndex - 1;
            currentChatIndex = currentChatIndex.clamp(0, chats.length - 1);
          }
        });

        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Chat deleted successfully")));
      } catch (e) {
        print('Error deleting chat: $e');
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text("Error deleting chat")));
      }
    }
  }

  Future<void> _submitQuestion() async {
    if ((_controller.text.trim().isEmpty && _selectedImage == null) ||
        selectedSubject == null)
      return;

    final String userMessage = _controller.text.trim();
    final String currentTime = DateFormat("hh:mm a").format(DateTime.now());
    final bool isFirstMessage = chatHistory.isEmpty;

    setState(() {
      _isLoading = true;
      chatHistory.add({
        "role": "user",
        "subject": selectedSubject!,
        "text": userMessage,
        "image": _selectedImage != null,
        "time": currentTime,
      });
    });

    // Save user message to Firestore
    if (chatSessionIds[currentChatIndex].isNotEmpty) {
      try {
        await FirebaseService().saveMessage(
          chatSessionId: chatSessionIds[currentChatIndex],
          role: "user",
          text: userMessage,
          subject: selectedSubject!,
          time: currentTime,
          hasImage: _selectedImage != null,
        );
      } catch (e) {
        print('Error saving user message: $e');
      }
    }

    if (isFirstMessage && chatSessionIds[currentChatIndex].isNotEmpty) {
      await _generateChatTitle(userMessage);
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (_scrollController.hasClients) {
        _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
      }
    });

    try {
      // Use retry logic for API calls
      final String aiResponse = await _callGeminiApiWithRetry(() async {
        return _selectedImage != null
            ? await _callGeminiVisionApi(userMessage)
            : await _callGeminiApi(userMessage);
      });

      final String aiResponseTime = DateFormat(
        "hh:mm a",
      ).format(DateTime.now());

      setState(() {
        chatHistory.add({
          "role": "ai",
          "text": aiResponse,
          "time": aiResponseTime,
          "subject": selectedSubject!,
        });
        _isLoading = false;
        _controller.clear();
        uploadedFile = null;
        _selectedImage = null;
      });

      if (chatSessionIds[currentChatIndex].isNotEmpty) {
        try {
          await FirebaseService().saveMessage(
            chatSessionId: chatSessionIds[currentChatIndex],
            role: "ai",
            text: aiResponse,
            subject: selectedSubject!,
            time: aiResponseTime,
            hasImage: false,
          );
        } catch (e) {
          print('Error saving AI message: $e');
        }
      }

      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_scrollController.hasClients) {
          _scrollController.jumpTo(_scrollController.position.maxScrollExtent);
        }
      });
    } catch (e) {
      String errorMessage;

      // Provide user-friendly error messages
      if (e.toString().contains('429')) {
        errorMessage =
            "I'm receiving too many requests right now. Please wait a moment and try again.";
      } else if (e.toString().contains('Rate limit exceeded')) {
        errorMessage = e.toString().replaceAll('Exception: ', '');
      } else {
        errorMessage = "Sorry, I encountered an error: ${e.toString()}";
      }

      final String errorTime = DateFormat("hh:mm a").format(DateTime.now());

      setState(() {
        _isLoading = false;
        chatHistory.add({
          "role": "ai",
          "text": errorMessage,
          "time": errorTime,
          "subject": selectedSubject!,
        });
      });

      if (chatSessionIds[currentChatIndex].isNotEmpty) {
        try {
          await FirebaseService().saveMessage(
            chatSessionId: chatSessionIds[currentChatIndex],
            role: "ai",
            text: errorMessage,
            subject: selectedSubject!,
            time: errorTime,
            hasImage: false,
          );
        } catch (firestoreError) {
          print('Error saving error message: $firestoreError');
        }
      }
    }
  }

  Future<void> _generateChatTitle(String firstMessage) async {
    try {
      final String title = await _callGeminiTitleApi(firstMessage);

      if (chatSessionIds[currentChatIndex].isNotEmpty) {
        await FirebaseService().updateChatSessionTitle(
          chatSessionIds[currentChatIndex],
          title,
        );
      }

      setState(() {
        chats[currentChatIndex]['title'] = title;
      });
    } catch (e) {
      print('Error generating chat title: $e');
      final String fallbackTitle = _createFallbackTitle(firstMessage);

      if (chatSessionIds[currentChatIndex].isNotEmpty) {
        await FirebaseService().updateChatSessionTitle(
          chatSessionIds[currentChatIndex],
          fallbackTitle,
        );
      }

      setState(() {
        chats[currentChatIndex]['title'] = fallbackTitle;
      });
    }
  }

  Future<String> _callGeminiTitleApi(String message) async {
    final Uri url = Uri.parse('$_geminiApiUrl?key=$_geminiApiKey');

    String prompt =
        "Generate a very short, concise title (max 4-5 words) for a chat conversation ";
    if (selectedSubject != null) {
      prompt += "about $selectedSubject ";
    }
    prompt +=
        "that starts with this message: \"$message\". Return only the title, no other text.";

    final Map<String, dynamic> requestBody = {
      "contents": [
        {
          "parts": [
            {"text": prompt},
          ],
        },
      ],
      "generationConfig": {
        "temperature": 0.7,
        "topK": 40,
        "topP": 0.95,
        "maxOutputTokens": 20,
      },
    };

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: json.encode(requestBody),
    );

    if (response.statusCode == 200) {
      final Map<String, dynamic> responseData = json.decode(response.body);
      if (responseData['candidates'] != null &&
          responseData['candidates'].isNotEmpty) {
        String title =
            responseData['candidates'][0]['content']['parts'][0]['text'];
        title = title.replaceAll('"', '').replaceAll("'", '').trim();
        return title.isNotEmpty ? title : _createFallbackTitle(message);
      } else {
        throw Exception('Invalid response format from Gemini API');
      }
    } else {
      throw Exception(
        'Failed to get response from Gemini API: ${response.statusCode}',
      );
    }
  }

  String _createFallbackTitle(String message) {
    final words = message.split(' ');
    if (words.length <= 5) {
      return message;
    } else {
      return words.take(5).join(' ') + '...';
    }
  }

  Future<String> _callGeminiApi(String prompt) async {
    final Uri url = Uri.parse('$_geminiApiUrl?key=$_geminiApiKey');

    final Map<String, dynamic> requestBody = {
      "contents": [
        {
          "parts": [
            {
              "text":
                  "You are an AI study assistant. Please provide helpful, educational responses to student questions. "
                  "The subject is: $selectedSubject. Question: $prompt",
            },
          ],
        },
      ],
      "generationConfig": {
        "temperature": 0.7,
        "topK": 40,
        "topP": 0.95,
        "maxOutputTokens": 1024,
      },
    };

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: json.encode(requestBody),
    );

    return _parseGeminiResponse(response);
  }

  Future<String> _callGeminiVisionApi(String prompt) async {
    final Uri url = Uri.parse('$_geminiApiUrl?key=$_geminiApiKey');

    final List<int> imageBytes = await _selectedImage!.readAsBytes();
    final String base64Image = base64Encode(imageBytes);

    final Map<String, dynamic> requestBody = {
      "contents": [
        {
          "parts": [
            if (prompt.isNotEmpty)
              {"text": "Subject: $selectedSubject. Question: $prompt"},
            {
              "inline_data": {"mime_type": "image/jpeg", "data": base64Image},
            },
          ],
        },
      ],
      "generationConfig": {
        "temperature": 0.7,
        "topK": 40,
        "topP": 0.95,
        "maxOutputTokens": 1024,
      },
    };

    final response = await http.post(
      url,
      headers: {'Content-Type': 'application/json'},
      body: json.encode(requestBody),
    );

    return _parseGeminiResponse(response);
  }

  String _parseGeminiResponse(http.Response response) {
    if (response.statusCode == 200) {
      final Map<String, dynamic> responseData = json.decode(response.body);
      if (responseData['candidates'] != null &&
          responseData['candidates'].isNotEmpty) {
        return responseData['candidates'][0]['content']['parts'][0]['text'];
      } else {
        throw Exception('Invalid response format from Gemini API');
      }
    } else if (response.statusCode == 429) {
      // Extract retry-after header if available
      final retryAfter = response.headers['retry-after'];
      throw Exception(
        'Rate limit exceeded. ${retryAfter != null ? "Retry after $retryAfter seconds." : "Please wait a moment and try again."}',
      );
    } else if (response.statusCode == 400) {
      throw Exception('Invalid request. Please check your input.');
    } else if (response.statusCode == 401 || response.statusCode == 403) {
      throw Exception(
        'API key error. Please check your API key configuration.',
      );
    } else if (response.statusCode >= 500) {
      throw Exception('Gemini service error. Please try again later.');
    } else {
      throw Exception(
        'Failed to get response from Gemini API: ${response.statusCode}',
      );
    }
  }

  Future<void> _pickImage() async {
    if (!_isImagePickerAvailable) return;

    try {
      final XFile? image = await _imagePicker.pickImage(
        source: ImageSource.gallery,
        maxWidth: 1024,
        maxHeight: 1024,
        imageQuality: 85,
      );

      if (image != null) {
        setState(() {
          _selectedImage = File(image.path);
          uploadedFile = null;
        });
      }
    } catch (e) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Failed to pick image: ${e.toString()}')),
      );
    }
  }

  void _removeImage() {
    setState(() {
      _selectedImage = null;
    });
  }

  Future<void> _selectChat(int index) async {
    setState(() {
      currentChatIndex = index;
    });

    if (allChats[index].isEmpty && chatSessionIds[index].isNotEmpty) {
      await _loadMessages(chatSessionIds[index], index);
    }

    _scaffoldKey.currentState?.openEndDrawer();
  }

  void _copyToClipboard(String text) {
    Clipboard.setData(ClipboardData(text: text));
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(SnackBar(content: Text("Copied to clipboard")));
  }

  Future<void> _regenerateResponse(int messageIndex) async {
    if (messageIndex <= 0 || messageIndex >= chatHistory.length) return;

    final userMessage = chatHistory[messageIndex - 1];
    final String userMessageText = userMessage["text"];
    final String userMessageSubject = userMessage["subject"];
    final String oldMessageId = chatHistory[messageIndex]["id"] ?? '';

    _safeSetState(() {
      chatHistory.removeAt(messageIndex);
      _isLoading = true;
    });

    if (chatSessionIds[currentChatIndex].isNotEmpty &&
        oldMessageId.isNotEmpty) {
      try {
        await FirebaseService().deleteMessage(oldMessageId);
      } catch (e) {
        print('Error deleting old message: $e');
      }
    }

    try {
      final String aiResponse = await _callGeminiApi(userMessageText);

      _safeSetState(() {
        chatHistory.insert(messageIndex, {
          "role": "ai",
          "text": aiResponse,
          "time": DateFormat("hh:mm a").format(DateTime.now()),
        });
        _isLoading = false;
      });

      if (chatSessionIds[currentChatIndex].isNotEmpty) {
        await FirebaseService().saveMessage(
          chatSessionId: chatSessionIds[currentChatIndex],
          role: "ai",
          text: aiResponse,
          subject: userMessageSubject,
          time: DateFormat("hh:mm a").format(DateTime.now()),
          hasImage: false,
        );
      }
    } catch (e) {
      final String errorMessage =
          "Sorry, I encountered an error: ${e.toString()}";

      _safeSetState(() {
        chatHistory.insert(messageIndex, {
          "role": "ai",
          "text": errorMessage,
          "time": DateFormat("hh:mm a").format(DateTime.now()),
        });
        _isLoading = false;
      });

      if (chatSessionIds[currentChatIndex].isNotEmpty) {
        await FirebaseService().saveMessage(
          chatSessionId: chatSessionIds[currentChatIndex],
          role: "ai",
          text: errorMessage,
          subject: userMessageSubject,
          time: DateFormat("hh:mm a").format(DateTime.now()),
          hasImage: false,
        );
      }
    }
  }

  void _editMessage(int index) {
    final message = chatHistory[index];
    final TextEditingController editController = TextEditingController(
      text: message["text"],
    );

    String? currentSubject = message["subject"];

    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) {
          return AlertDialog(
            title: Text("Edit Message"),
            content: Container(
              width: double.maxFinite,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (message["role"] == "user")
                    DropdownButtonFormField<String>(
                      decoration: InputDecoration(
                        labelText: "Subject",
                        border: OutlineInputBorder(),
                      ),
                      value: currentSubject,
                      items:
                          [
                                "Mathematics",
                                "Science",
                                "History",
                                "English",
                                "Other",
                              ]
                              .map(
                                (subject) => DropdownMenuItem(
                                  value: subject,
                                  child: Text(subject),
                                ),
                              )
                              .toList(),
                      onChanged: (value) {
                        setState(() {
                          currentSubject = value;
                        });
                      },
                    ),
                  if (message["role"] == "user") SizedBox(height: 16),
                  TextField(
                    controller: editController,
                    maxLines: 5,
                    decoration: InputDecoration(
                      border: OutlineInputBorder(),
                      hintText: "Edit your message",
                    ),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text("Cancel"),
              ),
              ElevatedButton(
                onPressed: () async {
                  final newText = editController.text.trim();
                  if (newText.isNotEmpty) {
                    setState(() {
                      chatHistory[index]["text"] = newText;
                      if (message["role"] == "user" && currentSubject != null) {
                        chatHistory[index]["subject"] = currentSubject;
                      }
                      _editingMessageIndex = null;
                    });

                    if (chatSessionIds[currentChatIndex].isNotEmpty &&
                        message["id"] != null) {
                      try {
                        if (message["role"] == "user") {
                          await FirebaseService().updateMessage(
                            message["id"],
                            newText,
                            subject: currentSubject,
                          );
                        } else {
                          await FirebaseService().updateMessage(
                            message["id"],
                            newText,
                          );
                        }
                      } catch (e) {
                        print('Error updating message: $e');
                      }
                    }

                    Navigator.pop(context);

                    if (message["role"] == "user" &&
                        index + 1 < chatHistory.length &&
                        chatHistory[index + 1]["role"] == "ai") {
                      await _regenerateResponse(index + 1);
                    }

                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          "Message updated and response regenerated",
                        ),
                      ),
                    );
                  }
                },
                child: Text("Save & Regenerate"),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildChatBubble(Map<String, dynamic> chat) {
    bool isUser = chat["role"] == "user";
    int messageIndex = chatHistory.indexOf(chat);
    bool isAiWithPreviousUser =
        !isUser &&
        messageIndex > 0 &&
        chatHistory[messageIndex - 1]["role"] == "user";

    return Container(
      margin: EdgeInsets.symmetric(vertical: 8, horizontal: 16),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment: isUser
            ? MainAxisAlignment.end
            : MainAxisAlignment.start,
        children: [
          if (!isUser)
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Constants.primaryColor,
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.smart_toy, color: Colors.white, size: 18),
            ),
          SizedBox(width: 8),
          Flexible(
            child: Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: isUser ? Constants.primaryColor : Colors.grey[100],
                borderRadius: BorderRadius.only(
                  topLeft: Radius.circular(16),
                  topRight: Radius.circular(16),
                  bottomLeft: isUser ? Radius.circular(16) : Radius.circular(4),
                  bottomRight: isUser
                      ? Radius.circular(4)
                      : Radius.circular(16),
                ),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black12,
                    blurRadius: 4,
                    offset: Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  if (isUser && chat["subject"] != null)
                    Text(
                      chat["subject"],
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: isUser ? Colors.white70 : Colors.black54,
                        fontSize: 12,
                      ),
                    ),
                  if (isUser && chat["image"] == true)
                    Column(
                      children: [
                        Container(
                          height: 150,
                          width: 150,
                          decoration: BoxDecoration(
                            borderRadius: BorderRadius.circular(8),
                            color: Colors.grey[200],
                          ),
                          child: Icon(
                            Icons.image,
                            size: 50,
                            color: Colors.grey[400],
                          ),
                        ),
                        SizedBox(height: 8),
                      ],
                    ),
                  if (chat["text"].isNotEmpty)
                    Text(
                      chat["text"],
                      style: TextStyle(
                        color: isUser ? Colors.white : Colors.black87,
                      ),
                    ),
                  SizedBox(height: 6),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        chat["time"],
                        style: TextStyle(
                          fontSize: 10,
                          color: isUser ? Colors.white70 : Colors.black54,
                        ),
                      ),
                      Row(
                        children: [
                          GestureDetector(
                            onTap: () => _copyToClipboard(chat["text"]),
                            child: Icon(
                              Icons.content_copy,
                              size: 14,
                              color: isUser ? Colors.white70 : Colors.black54,
                            ),
                          ),
                          SizedBox(width: 8),
                          if (isUser)
                            GestureDetector(
                              onTap: () => _editMessage(messageIndex),
                              child: Icon(
                                Icons.edit,
                                size: 14,
                                color: isUser ? Colors.white70 : Colors.black54,
                              ),
                            ),
                          SizedBox(width: 8),
                          if (!isUser && isAiWithPreviousUser)
                            GestureDetector(
                              onTap: () => _regenerateResponse(messageIndex),
                              child: Icon(
                                Icons.autorenew,
                                size: 14,
                                color: Colors.blue,
                              ),
                            ),
                          SizedBox(width: 8),
                          if (!isUser)
                            GestureDetector(
                              onTap: () =>
                                  _showFlagDialog(context, chat["text"]),
                              child: Text(
                                "Flag",
                                style: TextStyle(
                                  color: Colors.red,
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                        ],
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
          if (isUser) SizedBox(width: 8),
          if (isUser)
            Container(
              width: 32,
              height: 32,
              decoration: BoxDecoration(
                color: Colors.grey[300],
                shape: BoxShape.circle,
              ),
              child: Icon(Icons.person, color: Colors.grey[600], size: 18),
            ),
        ],
      ),
    );
  }

  void _showFlagDialog(BuildContext context, String messageText) {
    TextEditingController incorrectPartController = TextEditingController();

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: Constants.whiteColor,
        title: Text("Flag as Incorrect"),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text("Please specify which part of the response is incorrect:"),
            SizedBox(height: 16),
            TextField(
              controller: incorrectPartController,
              decoration: InputDecoration(
                hintText: "Incorrect part...",
                border: OutlineInputBorder(),
              ),
              maxLines: 3,
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () async {
              if (incorrectPartController.text.trim().isNotEmpty) {
                try {
                  await FirebaseService().flagChatMessage(
                    chatSessionId: chatSessionIds[currentChatIndex],
                    messageText: messageText,
                    incorrectPart: incorrectPartController.text.trim(),
                  );
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(content: Text("Thank you for your feedback!")),
                  );
                } catch (e) {
                  Navigator.pop(context);
                  ScaffoldMessenger.of(context).showSnackBar(
                    SnackBar(
                      content: Text("Error submitting flag. Please try again."),
                    ),
                  );
                }
              } else {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(content: Text("Please specify the incorrect part.")),
                );
              }
            },
            child: Text("Submit"),
          ),
        ],
      ),
    );
  }

  void _safeSetState(VoidCallback fn) {
    if (!_isDisposed && mounted) {
      setState(fn);
    }
  }

  Map<String, List<Map<String, String>>> _groupChatsByDate() {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final yesterday = today.subtract(Duration(days: 1));

    Map<String, List<Map<String, String>>> groupedChats = {};

    for (var chat in chats) {
      final chatTime = DateFormat('yyyy-MM-dd – kk:mm').parse(chat['time']!);
      final chatDate = DateTime(chatTime.year, chatTime.month, chatTime.day);

      String groupKey;

      if (chatDate == today) {
        groupKey = 'Today';
      } else if (chatDate == yesterday) {
        groupKey = 'Yesterday';
      } else if (chatDate.isAfter(today.subtract(Duration(days: 7)))) {
        groupKey = DateFormat('EEEE').format(chatDate);
      } else if (chatDate.year == now.year) {
        groupKey = DateFormat('MMMM').format(chatDate);
      } else {
        groupKey = DateFormat('MMMM yyyy').format(chatDate);
      }

      if (!groupedChats.containsKey(groupKey)) {
        groupedChats[groupKey] = [];
      }
      groupedChats[groupKey]!.add(chat);
    }

    return groupedChats;
  }

  Widget _buildGroupedChatList() {
    final groupedChats = _groupChatsByDate();
    final groupKeys = groupedChats.keys.toList()
      ..sort((a, b) {
        if (a == 'Today') return -1;
        if (b == 'Today') return 1;
        if (a == 'Yesterday') return -1;
        if (b == 'Yesterday') return 1;
        return b.compareTo(a);
      });

    return ListView.builder(
      physics: const ClampingScrollPhysics(),
      itemCount: groupKeys.length,
      itemBuilder: (context, index) {
        final groupKey = groupKeys[index];
        final groupChats = groupedChats[groupKey]!;
        final isExpanded = _expandedSections[groupKey] ?? false;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            InkWell(
              onTap: () {
                setState(() {
                  _expandedSections[groupKey] = !isExpanded;
                });
              },
              child: Container(
                padding: EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                color: Constants.secondaryTextColor.withOpacity(0.1),
                margin: EdgeInsets.only(bottom: 4),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      groupKey,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                        color: Constants.secondaryTextColor,
                      ),
                    ),
                    Row(
                      children: [
                        Text(
                          '${groupChats.length}',
                          style: TextStyle(
                            fontSize: 12,
                            color: Constants.secondaryTextColor,
                          ),
                        ),
                        SizedBox(width: 8),
                        Icon(
                          isExpanded ? Icons.expand_less : Icons.expand_more,
                          size: 16,
                          color: Constants.secondaryTextColor,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            if (isExpanded)
              ...groupChats.map((chat) {
                final actualIndex = chats.indexWhere(
                  (c) => c['id'] == chat['id'],
                );
                return ListTile(
                  title: Text(
                    chat['title']!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 14),
                  ),
                  subtitle: Text(
                    DateFormat('hh:mm a').format(
                      DateFormat('yyyy-MM-dd – kk:mm').parse(chat['time']!),
                    ),
                    style: TextStyle(fontSize: 12),
                  ),
                  onTap: () => _selectChat(actualIndex),
                  trailing: PopupMenuButton<String>(
                    icon: Icon(Icons.more_vert, size: 20),
                    itemBuilder: (context) => [
                      PopupMenuItem(
                        value: 'rename',
                        child: Row(
                          children: [
                            Icon(Icons.edit, size: 20),
                            SizedBox(width: 8),
                            Text("Rename"),
                          ],
                        ),
                      ),
                      PopupMenuItem(
                        value: 'delete',
                        child: Row(
                          children: [
                            Icon(Icons.delete, color: Colors.red, size: 20),
                            SizedBox(width: 8),
                            Text("Delete", style: TextStyle(color: Colors.red)),
                          ],
                        ),
                      ),
                    ],
                    onSelected: (value) {
                      if (value == 'rename') {
                        _renameChat(actualIndex);
                      } else if (value == 'delete') {
                        _deleteChat(actualIndex);
                      }
                    },
                  ),
                );
              }).toList(),
          ],
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final bool hasValidChat =
        currentChatIndex >= 0 && currentChatIndex < allChats.length;
    final List<Map<String, dynamic>> currentChat = hasValidChat
        ? allChats[currentChatIndex]
        : [];

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Constants.backgroundColor,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        elevation: 0,
        automaticallyImplyLeading: false,
        title: Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            IconButton(
              icon: Icon(
                Icons.arrow_back,
                color: Constants.primaryColor,
                size: 28,
              ),
              onPressed: () => Navigator.pop(context),
            ),
            Text(
              'Ask & Answer',
              style: TextStyle(
                fontSize: 20,
                fontWeight: FontWeight.bold,
                color: Constants.primaryColor,
              ),
            ),
            Row(
              children: [
                IconButton(
                  icon: Icon(
                    Icons.add_comment_outlined,
                    color: Constants.primaryColor,
                    size: 28,
                  ),
                  onPressed: _createNewChat,
                ),
                IconButton(
                  icon: Icon(
                    Icons.history,
                    color: Constants.primaryColor,
                    size: 28,
                  ),
                  onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                ),
              ],
            ),
          ],
        ),
      ),
      drawer: Drawer(
        child: Column(
          children: [
            Container(
              padding: EdgeInsets.only(top: 50, bottom: 20),
              decoration: BoxDecoration(
                color: Constants.primaryColor,
                borderRadius: BorderRadius.only(
                  bottomLeft: Radius.circular(16),
                  bottomRight: Radius.circular(16),
                ),
              ),
              child: Center(
                child: Text(
                  "Chat History",
                  style: TextStyle(
                    color: Colors.white,
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ),
            Expanded(
              child: chats.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(
                            Icons.chat_bubble_outline,
                            size: 64,
                            color: Constants.secondaryTextColor,
                          ),
                          SizedBox(height: 16),
                          Text(
                            "No chats yet",
                            style: TextStyle(
                              fontSize: 16,
                              color: Constants.secondaryTextColor,
                            ),
                          ),
                          SizedBox(height: 8),
                          Text(
                            "Start a conversation to see your chat history",
                            textAlign: TextAlign.center,
                            style: TextStyle(
                              color: Constants.secondaryTextColor,
                            ),
                          ),
                        ],
                      ),
                    )
                  : _buildGroupedChatList(),
            ),
            Container(
              padding: EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                border: Border(
                  top: BorderSide(color: Colors.grey[200]!, width: 1),
                ),
              ),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: _createNewChat,
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Constants.primaryColor,
                    padding: EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.add, color: Colors.white),
                      SizedBox(width: 8),
                      Text(
                        "New Chat",
                        style: TextStyle(color: Colors.white, fontSize: 16),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      body: Column(
        children: [
          Expanded(
            child: !hasValidChat || currentChat.isEmpty
                ? Center(
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          Icons.chat_bubble_outline,
                          size: 64,
                          color: Constants.secondaryTextColor,
                        ),
                        SizedBox(height: 16),
                        Text(
                          "Start a new chat by asking a question!",
                          style: TextStyle(
                            fontSize: 16,
                            color: Constants.secondaryTextColor,
                          ),
                        ),
                      ],
                    ),
                  )
                : Stack(
                    children: [
                      ListView.builder(
                        controller: _scrollController,
                        itemCount: currentChat.length,
                        itemBuilder: (context, index) =>
                            _buildChatBubble(currentChat[index]),
                      ),
                      if (_isLoading)
                        Positioned(
                          bottom: 0,
                          left: 0,
                          right: 0,
                          child: LinearProgressIndicator(
                            backgroundColor: Constants.primaryColor.withOpacity(
                              0.2,
                            ),
                            valueColor: AlwaysStoppedAnimation<Color>(
                              Constants.primaryColor,
                            ),
                          ),
                        ),
                    ],
                  ),
          ),
          Divider(height: 1),
          Container(
            padding: EdgeInsets.all(16),
            color: Colors.white,
            child: Column(
              children: [
                DropdownButtonFormField<String>(
                  decoration: InputDecoration(
                    contentPadding: EdgeInsets.symmetric(
                      horizontal: 16,
                      vertical: 12,
                    ),
                    labelText: "Subject",
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(
                        color: Constants.primaryColor,
                        width: 2,
                      ),
                    ),
                  ),
                  value: selectedSubject,
                  items:
                      ["Mathematics", "Science", "History", "English", "Other"]
                          .map(
                            (subject) => DropdownMenuItem(
                              value: subject,
                              child: Text(subject),
                            ),
                          )
                          .toList(),
                  onChanged: (value) {
                    setState(() {
                      selectedSubject = value;
                    });
                  },
                ),
                SizedBox(height: 12),
                if (_selectedImage != null)
                  Column(
                    children: [
                      Stack(
                        children: [
                          Container(
                            height: 100,
                            width: 100,
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(12),
                              image: DecorationImage(
                                image: FileImage(_selectedImage!),
                                fit: BoxFit.cover,
                              ),
                            ),
                          ),
                          Positioned(
                            top: -10,
                            right: -10,
                            child: IconButton(
                              icon: Icon(
                                Icons.close,
                                color: Colors.red,
                                size: 20,
                              ),
                              onPressed: _removeImage,
                            ),
                          ),
                        ],
                      ),
                      SizedBox(height: 12),
                    ],
                  ),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _controller,
                        decoration: InputDecoration(
                          contentPadding: EdgeInsets.symmetric(
                            horizontal: 16,
                            vertical: 12,
                          ),
                          hintText: "Type your question...",
                          hintStyle: TextStyle(
                            color: Colors.grey,
                            fontSize: 16,
                          ),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(24),
                            borderSide: BorderSide(
                              color: Constants.primaryColor,
                              width: 2,
                            ),
                          ),
                          suffixIcon: IconButton(
                            icon: Icon(Icons.clear, size: 20),
                            onPressed: () => _controller.clear(),
                          ),
                        ),
                      ),
                    ),
                    SizedBox(width: 8),
                    IconButton(
                      icon: Icon(
                        Icons.image,
                        color: Constants.primaryColor,
                        size: 28,
                      ),
                      onPressed: _pickImage,
                    ),
                    SizedBox(width: 8),
                    Container(
                      decoration: BoxDecoration(
                        color:
                            (_isLoading ||
                                selectedSubject == null ||
                                (_controller.text.isEmpty &&
                                    _selectedImage == null) ||
                                !hasValidChat)
                            ? Constants.secondaryTextColor.withOpacity(0.4)
                            : Constants.primaryColor,
                        shape: BoxShape.circle,
                      ),
                      child: IconButton(
                        icon: Icon(
                          Icons.send,
                          color:
                              (_isLoading ||
                                  selectedSubject == null ||
                                  (_controller.text.isEmpty &&
                                      _selectedImage == null) ||
                                  !hasValidChat)
                              ? Constants.secondaryTextColor.withOpacity(0.5)
                              : Constants.whiteColor,
                        ),
                        onPressed:
                            (_isLoading ||
                                selectedSubject == null ||
                                (_controller.text.isEmpty &&
                                    _selectedImage == null) ||
                                !hasValidChat)
                            ? null
                            : _submitQuestion,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  @override
  void dispose() {
    _isDisposed = true;
    _scrollController.dispose();
    _controller.dispose();
    super.dispose();
  }
}

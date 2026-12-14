import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:hello_farmer/models/chat_message.dart';
import 'package:hello_farmer/services/chat_service.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/services/notification_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';

class ChatScreen extends StatefulWidget {
  final String currentUserId;
  final String currentUserName;
  final String otherUserId;
  final String otherUserName;

  const ChatScreen({
    super.key,
    required this.currentUserId,
    required this.currentUserName,
    required this.otherUserId,
    required this.otherUserName,
  });

  @override
  State<ChatScreen> createState() => _ChatScreenState();
}

class _ChatScreenState extends State<ChatScreen> {
  final ChatService _chatService = ChatService();
  final TextEditingController _messageController = TextEditingController();
  late final String _chatId = _chatService.getChatId(widget.currentUserId, widget.otherUserId);
  late final Stream<List<ChatMessage>> _messages = _chatService.getMessages(_chatId);
  late String _otherUserName = widget.otherUserName;
  String? _otherUserPhone;
  bool _markingRead = false;

  String get _lang => Provider.of<LanguageService>(context, listen: false).locale.languageCode;

  @override
  void initState() {
    super.initState();
    NotificationService().activeChatId = _chatId;
    _chatService.markMessagesAsDelivered(_chatId, widget.currentUserId);
    _fetchOtherUser();
    _messageController.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    final notifications = NotificationService();
    if (notifications.activeChatId == _chatId) notifications.activeChatId = null;
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _fetchOtherUser() async {
    final doc = await FirebaseFirestore.instance.collection('users').doc(widget.otherUserId).get();
    if (!doc.exists || !mounted) return;
    setState(() {
      _otherUserPhone = doc.data()?['phone'] as String?;
      final name = (doc.data()?['name'] as String?)?.trim();
      if (name != null && name.isNotEmpty) _otherUserName = name;
    });
  }

  Future<void> _makeCall() async {
    if (_otherUserPhone == null || _otherUserPhone!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('phone_not_available', _lang))));
      return;
    }
    await launchUrl(Uri.parse('tel:$_otherUserPhone'), mode: LaunchMode.externalApplication);
  }

  /// Marks the other person's messages read as they arrive while this chat is open.
  void _markReadIfNeeded(List<ChatMessage> messages) {
    final hasUnread = messages.any((m) => m.senderId != widget.currentUserId && !m.isRead);
    if (!hasUnread || _markingRead) return;
    _markingRead = true;
    _chatService
        .markMessagesAsRead(_chatId, widget.currentUserId)
        .whenComplete(() => _markingRead = false);
  }

  void _sendMessage() {
    final text = _messageController.text.trim();
    if (text.isEmpty) return;
    _chatService.sendMessage(
      chatId: _chatId,
      senderId: widget.currentUserId,
      senderName: widget.currentUserName,
      receiverId: widget.otherUserId,
      message: text,
    );
    _messageController.clear();
  }

  String _dayLabel(DateTime day, String lang) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final date = DateTime(day.year, day.month, day.day);
    if (date == today) return tr('today', lang);
    if (date == today.subtract(const Duration(days: 1))) return tr('yesterday', lang);
    return DateFormat(date.year == now.year ? 'd MMM' : 'd MMM y').format(date);
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;
    final canSend = _messageController.text.trim().isNotEmpty;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        titleSpacing: 0,
        title: Row(
          children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: AppColors.primarySoft,
              child: Text(
                _otherUserName.isEmpty ? '?' : _otherUserName.substring(0, 1).toUpperCase(),
                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(child: Text(_otherUserName, overflow: TextOverflow.ellipsis)),
          ],
        ),
        actions: [
          IconButton(
            tooltip: tr('call', lang),
            icon: const Icon(Icons.call_outlined),
            onPressed: _makeCall,
          ),
        ],
      ),
      body: Column(
        children: [
          Expanded(
            child: StreamBuilder<List<ChatMessage>>(
              stream: _messages,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return EmptyState(icon: Icons.cloud_off_rounded, title: tr('error', lang), message: '${snapshot.error}');
                }
                if (!snapshot.hasData) {
                  return const Center(child: CircularProgressIndicator());
                }

                final messages = snapshot.data!;
                if (messages.isEmpty) {
                  return EmptyState(
                    icon: Icons.chat_bubble_outline_rounded,
                    title: tr('no_messages', lang),
                    message: tr('say_hi', lang),
                  );
                }
                _markReadIfNeeded(messages);

                return ListView.builder(
                  reverse: true,
                  padding: const EdgeInsets.fromLTRB(12, 12, 12, 8),
                  itemCount: messages.length,
                  itemBuilder: (context, index) {
                    final message = messages[index];
                    final time = message.timestamp.toDate();
                    // The list is reversed, so the day header goes above the oldest message of each day.
                    final older = index + 1 < messages.length ? messages[index + 1].timestamp.toDate() : null;
                    final startsDay = older == null || !DateUtils.isSameDay(older, time);
                    return Column(
                      children: [
                        if (startsDay) _DayChip(label: _dayLabel(time, lang)),
                        _MessageBubble(message: message, isMe: message.senderId == widget.currentUserId),
                      ],
                    );
                  },
                );
              },
            ),
          ),
          Container(
            decoration: const BoxDecoration(
              color: AppColors.surface,
              border: Border(top: BorderSide(color: AppColors.outline)),
            ),
            child: SafeArea(
              top: false,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 8, 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _messageController,
                        minLines: 1,
                        maxLines: 5,
                        textCapitalization: TextCapitalization.sentences,
                        textInputAction: TextInputAction.send,
                        onSubmitted: (_) => _sendMessage(),
                        decoration: InputDecoration(
                          hintText: tr('type_message', lang),
                          filled: true,
                          fillColor: AppColors.background,
                          contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.xl),
                            borderSide: BorderSide.none,
                          ),
                          enabledBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.xl),
                            borderSide: BorderSide.none,
                          ),
                          focusedBorder: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(AppRadius.xl),
                            borderSide: const BorderSide(color: AppColors.primary),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      tooltip: tr('send', lang),
                      onPressed: canSend ? _sendMessage : null,
                      style: IconButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        disabledBackgroundColor: AppColors.outline,
                        minimumSize: const Size(48, 48),
                      ),
                      icon: const Icon(Icons.send_rounded, color: Colors.white, size: 20),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DayChip extends StatelessWidget {
  final String label;

  const _DayChip({required this.label});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 10),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(AppRadius.xl),
          border: Border.all(color: AppColors.outline),
        ),
        child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.inkMuted, fontWeight: FontWeight.w600)),
      ),
    );
  }
}

class _MessageBubble extends StatelessWidget {
  final ChatMessage message;
  final bool isMe;

  const _MessageBubble({required this.message, required this.isMe});

  @override
  Widget build(BuildContext context) {
    final metaColor = isMe ? Colors.white.withValues(alpha: 0.75) : AppColors.inkFaint;

    return Align(
      alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxWidth: MediaQuery.sizeOf(context).width * 0.78),
        child: Container(
          margin: const EdgeInsets.symmetric(vertical: 3),
          padding: const EdgeInsets.fromLTRB(14, 9, 12, 7),
          decoration: BoxDecoration(
            color: isMe ? AppColors.primary : AppColors.surface,
            border: isMe ? null : Border.all(color: AppColors.outline),
            borderRadius: BorderRadius.only(
              topLeft: const Radius.circular(18),
              topRight: const Radius.circular(18),
              bottomLeft: Radius.circular(isMe ? 18 : 4),
              bottomRight: Radius.circular(isMe ? 4 : 18),
            ),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Align(
                alignment: Alignment.centerLeft,
                widthFactor: 1,
                child: Text(
                  message.message,
                  style: TextStyle(color: isMe ? Colors.white : AppColors.ink, fontSize: 15, height: 1.3),
                ),
              ),
              const SizedBox(height: 3),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(DateFormat('HH:mm').format(message.timestamp.toDate()), style: TextStyle(color: metaColor, fontSize: 11)),
                  if (isMe) ...[
                    const SizedBox(width: 4),
                    Icon(
                      message.isRead || message.isDelivered ? Icons.done_all_rounded : Icons.done_rounded,
                      size: 15,
                      color: message.isRead ? const Color(0xFFB3E5FC) : metaColor,
                    ),
                  ],
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }
}

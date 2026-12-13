import 'package:flutter/material.dart';
import 'package:hello_farmer/services/notification_service.dart';

class NotificationListener extends StatefulWidget {
  final Widget child;

  const NotificationListener({super.key, required this.child});

  @override
  State<NotificationListener> createState() => _NotificationListenerState();
}

class _NotificationListenerState extends State<NotificationListener> {
  final _notificationService = NotificationService();
  late final _notifications = _notificationService.getNotifications();
  String? _lastNotificationId;

  @override
  void initState() {
    super.initState();
    _notificationService.initialize();
  }

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: _notifications,
      builder: (context, snapshot) {
        if (snapshot.hasData && snapshot.data!.isNotEmpty) {
          final latestNotification = snapshot.data!.first;
          final notificationId = latestNotification.id;
          
          if (_lastNotificationId != notificationId) {
            _lastNotificationId = notificationId;
            final data = latestNotification.data();
            
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _present(notificationId, data);
            });
          }
        }
        
        return widget.child;
      },
    );
  }

  Future<void> _present(String notificationId, Map<String, dynamic> data) async {
    final title = data['title'] as String? ?? '';
    final message = data['message'] as String? ?? '';
    final isOpenChat = data['chatId'] != null && data['chatId'] == _notificationService.activeChatId;

    if (!isOpenChat) {
      if (_notificationService.supportsSystemNotifications) {
        try {
          await _notificationService.showSystemNotification(
            id: notificationId.hashCode,
            title: title,
            body: message,
          );
        } catch (e) {
          debugPrint('System notification failed: $e');
        }
      } else if (mounted) {
        _notificationService.showInAppNotification(context, title, message);
      }
    }
    await _notificationService.markAsRead(notificationId);
  }
}

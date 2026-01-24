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
  String? _lastNotificationId;

  @override
  Widget build(BuildContext context) {
    return StreamBuilder(
      stream: _notificationService.getNotifications(),
      builder: (context, snapshot) {
        if (snapshot.hasData && snapshot.data!.docs.isNotEmpty) {
          final latestNotification = snapshot.data!.docs.first;
          final notificationId = latestNotification.id;
          
          if (_lastNotificationId != notificationId) {
            _lastNotificationId = notificationId;
            final data = latestNotification.data() as Map<String, dynamic>;
            
            WidgetsBinding.instance.addPostFrameCallback((_) {
              _notificationService.showInAppNotification(
                context,
                data['title'] ?? '',
                data['message'] ?? '',
              );
              _notificationService.markAsRead(notificationId);
            });
          }
        }
        
        return widget.child;
      },
    );
  }
}

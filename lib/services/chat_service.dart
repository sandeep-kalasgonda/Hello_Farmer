import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hello_farmer/models/chat_message.dart';
import 'package:hello_farmer/services/notification_service.dart';

class ChatService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  String getChatId(String userId1, String userId2) {
    final ids = [userId1, userId2]..sort();
    final chatId = '${ids[0]}_${ids[1]}';
    print('Chat ID generated: $chatId from users: $userId1 and $userId2');
    return chatId;
  }

  Stream<List<ChatMessage>> getMessages(String chatId) {
    return _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .orderBy('timestamp', descending: true)
        .snapshots()
        .map((snapshot) => snapshot.docs.map((doc) => ChatMessage.fromFirestore(doc)).toList());
  }

  Future<void> sendMessage({
    required String chatId,
    required String senderId,
    required String senderName,
    required String receiverId,
    required String message,
  }) async {
    final chatRef = _firestore.collection('chats').doc(chatId);
    
    await chatRef.set({
      'participants': [senderId, receiverId],
      'lastMessage': message,
      'lastMessageTime': FieldValue.serverTimestamp(),
      'lastSenderId': senderId,
    }, SetOptions(merge: true));

    await chatRef.collection('messages').add({
      'senderId': senderId,
      'senderName': senderName,
      'message': message,
      'timestamp': FieldValue.serverTimestamp(),
      'isRead': false,
      'isDelivered': true,
    });

    // The message is already sent; a failed notification shouldn't surface as a send error.
    try {
      await NotificationService().createNotification(
        userId: receiverId,
        title: senderName,
        message: message,
        type: 'chat',
        chatId: chatId,
      );
    } catch (_) {}
  }

  Future<void> markMessagesAsDelivered(String chatId, String currentUserId) async {
    final snapshot = await _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .where('isDelivered', isEqualTo: false)
        .get();

    final batch = _firestore.batch();
    for (var doc in snapshot.docs) {
      if (doc.data()['senderId'] != currentUserId) {
        batch.update(doc.reference, {'isDelivered': true});
      }
    }
    await batch.commit();
  }

  Future<void> markMessagesAsRead(String chatId, String currentUserId) async {
    final snapshot = await _firestore
        .collection('chats')
        .doc(chatId)
        .collection('messages')
        .where('isRead', isEqualTo: false)
        .get();

    final batch = _firestore.batch();
    for (var doc in snapshot.docs) {
      if (doc.data()['senderId'] != currentUserId) {
        batch.update(doc.reference, {'isRead': true});
      }
    }
    await batch.commit();
  }
}

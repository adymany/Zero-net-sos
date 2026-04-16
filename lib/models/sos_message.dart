import 'dart:convert';

class SOSMessage {
  final String id;
  final String senderId;
  final String content;
  final int timestamp;
  bool isSynced;

  SOSMessage({
    required this.id,
    required this.senderId,
    required this.content,
    required this.timestamp,
    this.isSynced = false,
  });

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'senderId': senderId,
      'content': content,
      'timestamp': timestamp,
    };
  }

  factory SOSMessage.fromJson(Map<String, dynamic> json) {
    return SOSMessage(
      id: json['id'] as String,
      senderId: json['senderId'] as String,
      content: json['content'] as String,
      timestamp: json['timestamp'] as int,
    );
  }
}

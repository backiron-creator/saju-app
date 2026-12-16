// AI 사주 상담 모델

class AiStatus {
  const AiStatus({required this.available, required this.ready, required this.mode, required this.price,
      required this.dailyLimit, required this.usedToday, required this.consent, required this.balance,
      required this.suggestions, this.testing = false, this.freeLeft = 0});

  /// 이 계정에 상담을 열어 줄지(운영자만 시험·모두 공개)
  final bool available;

  /// 서버에 AI 키가 있어 실제로 답할 수 있는지
  final bool ready;
  final String mode; // off | admin | beta | on
  final int price, dailyLimit, usedToday, balance;
  final bool consent;
  final List<String> suggestions;

  /// 아직 모두에게 공개 전(운영자·시험 회원만)
  final bool testing;

  /// 포인트 없이 물을 수 있는 남은 질문 수(첫 질문 무료)
  final int freeLeft;

  /// 다음 질문에 실제로 드는 포인트
  int get nextPrice => freeLeft > 0 ? 0 : price;

  factory AiStatus.fromJson(Map<String, dynamic> j) => AiStatus(
        available: j['available'] as bool? ?? false,
        ready: j['ready'] as bool? ?? false,
        mode: j['mode'] as String? ?? 'off',
        price: (j['price'] as num?)?.toInt() ?? 0,
        dailyLimit: (j['daily_limit'] as num?)?.toInt() ?? 0,
        usedToday: (j['used_today'] as num?)?.toInt() ?? 0,
        consent: j['consent'] as bool? ?? false,
        balance: (j['balance'] as num?)?.toInt() ?? 0,
        suggestions: ((j['suggestions'] as List?) ?? const []).map((e) => '$e').toList(),
        testing: j['testing'] as bool? ?? (j['mode'] == 'admin' || j['mode'] == 'beta'),
        freeLeft: (j['free_left'] as num?)?.toInt() ?? 0,
      );
}

class AiMessage {
  const AiMessage({required this.id, required this.role, required this.content, required this.status,
      required this.points});
  final int id;
  final String role, content, status;
  final int points;

  bool get mine => role == 'user';

  factory AiMessage.fromJson(Map<String, dynamic> j) => AiMessage(
        id: (j['id'] as num).toInt(),
        role: j['role'] as String,
        content: j['content'] as String,
        status: j['status'] as String? ?? 'ok',
        points: (j['points'] as num?)?.toInt() ?? 0,
      );
}

class AiChatBrief {
  const AiChatBrief({required this.id, required this.profileId, required this.title, required this.updatedAt});
  final String id, profileId, title;
  final DateTime updatedAt;

  factory AiChatBrief.fromJson(Map<String, dynamic> j) => AiChatBrief(
        id: j['id'] as String,
        profileId: j['profile_id'] as String,
        title: j['title'] as String,
        updatedAt: DateTime.parse(j['updated_at'] as String).toLocal(),
      );
}

class AiChat {
  const AiChat({required this.id, required this.profileId, required this.messages});
  final String id, profileId;
  final List<AiMessage> messages;

  factory AiChat.fromJson(Map<String, dynamic> j) => AiChat(
        id: j['id'] as String,
        profileId: j['profile_id'] as String,
        messages: (j['messages'] as List).map((e) => AiMessage.fromJson((e as Map).cast())).toList(),
      );
}

class AiAskResult {
  const AiAskResult({required this.chatId, required this.question, required this.answer, required this.balance,
      required this.usedToday});
  final String chatId;
  final AiMessage question, answer;
  final int balance, usedToday;

  factory AiAskResult.fromJson(Map<String, dynamic> j) => AiAskResult(
        chatId: j['chat_id'] as String,
        question: AiMessage.fromJson((j['question'] as Map).cast()),
        answer: AiMessage.fromJson((j['answer'] as Map).cast()),
        balance: (j['balance'] as num).toInt(),
        usedToday: (j['used_today'] as num).toInt(),
      );
}

/// One comment, or one reply under a top-level comment.
class Comment {
  final int id;
  final String articleId;

  /// The top-level comment this replies to; null on a top-level comment.
  final int? parentCommentId;
  final String body;

  /// The commenter's account id: what a block is made against.
  final String authorId;
  final String authorName;

  /// Whom a reply answers, when it answers another reply — shown as "@name".
  final String? replyToName;
  final int likeCount;
  final int replyCount;
  final bool likedByMe;

  /// The reader's own dislike. Dislikes are never counted in public.
  final bool dislikedByMe;
  final bool isMine;
  final bool isPinned;

  /// Held back pending review. Only ever true on the reader's own comment.
  final bool isHidden;
  final bool isEdited;
  final DateTime createdAt;

  const Comment({
    required this.id,
    required this.articleId,
    required this.body,
    required this.authorName,
    required this.createdAt,
    this.authorId = '',
    this.parentCommentId,
    this.replyToName,
    this.likeCount = 0,
    this.replyCount = 0,
    this.likedByMe = false,
    this.dislikedByMe = false,
    this.isMine = false,
    this.isPinned = false,
    this.isHidden = false,
    this.isEdited = false,
  });

  bool get isReply => parentCommentId != null;

  factory Comment.fromJson(Map<String, dynamic> json) => Comment(
    id: (json['id'] as num).toInt(),
    articleId: json['articleId'] as String? ?? '',
    parentCommentId: (json['parentCommentId'] as num?)?.toInt(),
    body: json['body'] as String? ?? '',
    authorId: json['authorId'] as String? ?? '',
    authorName: json['authorName'] as String? ?? 'User',
    replyToName: json['replyToName'] as String?,
    likeCount: (json['likeCount'] as num?)?.toInt() ?? 0,
    replyCount: (json['replyCount'] as num?)?.toInt() ?? 0,
    likedByMe: json['likedByMe'] as bool? ?? false,
    dislikedByMe: json['dislikedByMe'] as bool? ?? false,
    isMine: json['isMine'] as bool? ?? false,
    isPinned: json['isPinned'] as bool? ?? false,
    isHidden: json['isHidden'] as bool? ?? false,
    isEdited: json['isEdited'] as bool? ?? false,
    createdAt:
        DateTime.tryParse(json['createdAt'] as String? ?? '')?.toLocal() ??
        DateTime.now(),
  );

  Comment copyWith({
    String? body,
    int? likeCount,
    int? replyCount,
    bool? likedByMe,
    bool? dislikedByMe,
    bool? isEdited,
    bool? isPinned,
  }) => Comment(
    id: id,
    articleId: articleId,
    parentCommentId: parentCommentId,
    body: body ?? this.body,
    authorId: authorId,
    authorName: authorName,
    replyToName: replyToName,
    likeCount: likeCount ?? this.likeCount,
    replyCount: replyCount ?? this.replyCount,
    likedByMe: likedByMe ?? this.likedByMe,
    dislikedByMe: dislikedByMe ?? this.dislikedByMe,
    isMine: isMine,
    isPinned: isPinned ?? this.isPinned,
    isHidden: isHidden,
    isEdited: isEdited ?? this.isEdited,
    createdAt: createdAt,
  );
}

/// A commenter the reader has blocked, as the list to unblock from shows them.
class BlockedCommenter {
  final String userId;
  final String name;
  final DateTime blockedAt;

  const BlockedCommenter({
    required this.userId,
    required this.name,
    required this.blockedAt,
  });

  factory BlockedCommenter.fromJson(Map<String, dynamic> json) =>
      BlockedCommenter(
        userId: json['userId'] as String? ?? '',
        name: json['name'] as String? ?? 'User',
        blockedAt:
            DateTime.tryParse(json['blockedAt'] as String? ?? '')?.toLocal() ??
            DateTime.now(),
      );
}

/// One page of comments or replies.
class CommentPage {
  final List<Comment> items;
  final int total;
  final bool hasMore;

  /// A moderator has switched off new comments on the article.
  final bool isClosed;

  const CommentPage({
    this.items = const [],
    this.total = 0,
    this.hasMore = false,
    this.isClosed = false,
  });

  factory CommentPage.fromJson(Map<String, dynamic> json) => CommentPage(
    items: (json['items'] as List<dynamic>? ?? const [])
        .map((e) => Comment.fromJson(e as Map<String, dynamic>))
        .toList(),
    total: (json['total'] as num?)?.toInt() ?? 0,
    hasMore: json['hasMore'] as bool? ?? false,
    isClosed: json['isClosed'] as bool? ?? false,
  );
}

enum CommentSort {
  top,
  newest;

  String get apiValue => name;
  String get label => this == top ? 'Top' : 'Newest';
}

/// The reasons the API accepts for a report, with the words the reader sees.
const commentReportReasons = <String, String>{
  'spam': 'Spam',
  'abuse': 'Abuse or harassment',
  'hate': 'Hate speech',
  'misinformation': 'False information',
  'other': 'Something else',
};

/// A comment as the translator put it into the reader's language.
/// [isSameLanguage]: it was written in that language already, and [text] is
/// the comment as written.
class CommentTranslation {
  final String text;
  final String? sourceLanguage;
  final bool isSameLanguage;

  const CommentTranslation({
    required this.text,
    this.sourceLanguage,
    this.isSameLanguage = false,
  });

  factory CommentTranslation.fromJson(Map<String, dynamic> json) =>
      CommentTranslation(
        text: json['text'] as String? ?? '',
        sourceLanguage: json['sourceLanguage'] as String?,
        isSameLanguage: json['isSameLanguage'] as bool? ?? false,
      );
}

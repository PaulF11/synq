class QuizSummary {
  const QuizSummary({
    required this.title,
    required this.subject,
    required this.description,
    required this.questions,
    required this.minutes,
    required this.difficulty,
    required this.rating,
    this.id,
    this.ownerId,
    this.published = true,
  });

  final String title;
  final String subject;
  final String description;
  final int questions;
  final int minutes;
  final String difficulty;
  final double rating;
  final String? id;
  final String? ownerId;
  final bool published;
}

class DiscussionPost {
  const DiscussionPost({
    required this.title,
    required this.subject,
    required this.author,
    required this.answers,
    required this.age,
    this.id,
    this.body,
    this.authorId,
  });

  final String? id;
  final String? authorId;
  final String title;
  final String subject;
  final String author;
  final int answers;
  final String age;
  final String? body;
}

class StudyMaterial {
  const StudyMaterial({
    required this.title,
    required this.subject,
    required this.uploader,
    required this.size,
    this.description,
    this.id,
    this.uploaderId,
    this.fileExtension,
  });

  final String? id;
  final String? uploaderId;
  final String? fileExtension;
  final String title;
  final String? description;
  final String subject;
  final String uploader;
  final String size;
}

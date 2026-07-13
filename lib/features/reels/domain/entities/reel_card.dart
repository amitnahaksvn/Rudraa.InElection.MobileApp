import 'package:equatable/equatable.dart';
import 'leaning_data.dart';

enum FactCheck { verified, disputed, falseInfo, none }

enum CardType { hook, poll, blindspot, split, sentiment, news }

// ── Shared base ───────────────────────────────────────────────────────────────

abstract class ReelCard extends Equatable {
  final String id;
  final String topic;
  final FactCheck factCheck;
  final int readers;
  final int likes;
  final int comments;
  final int shares;
  final LeaningData leaning;
  final List<OutletDot> outlets;

  const ReelCard({
    required this.id,
    required this.topic,
    required this.factCheck,
    required this.readers,
    required this.likes,
    required this.comments,
    required this.shares,
    required this.leaning,
    required this.outlets,
  });

  CardType get type;
}

// ── Hook ─────────────────────────────────────────────────────────────────────

class HookCard extends ReelCard {
  final String headline;
  final String hook;
  final String reveal;

  const HookCard({
    required super.id,
    required super.topic,
    required super.factCheck,
    required super.readers,
    required super.likes,
    required super.comments,
    required super.shares,
    required super.leaning,
    required super.outlets,
    required this.headline,
    required this.hook,
    required this.reveal,
  });

  @override
  CardType get type => CardType.hook;

  @override
  List<Object?> get props => [id, headline];
}

// ── Poll ─────────────────────────────────────────────────────────────────────

class PollCard extends ReelCard {
  final String headline;
  final String prompt;
  final String actualLean;

  const PollCard({
    required super.id,
    required super.topic,
    required super.factCheck,
    required super.readers,
    required super.likes,
    required super.comments,
    required super.shares,
    required super.leaning,
    required super.outlets,
    required this.headline,
    required this.prompt,
    required this.actualLean,
  });

  @override
  CardType get type => CardType.poll;

  @override
  List<Object?> get props => [id, headline];
}

// ── Blindspot ─────────────────────────────────────────────────────────────────

class AlternativeFrame extends Equatable {
  final String outlet;
  final String frame;
  final String lean;

  const AlternativeFrame({
    required this.outlet,
    required this.frame,
    required this.lean,
  });

  @override
  List<Object?> get props => [outlet, frame, lean];
}

class BlindspotCard extends ReelCard {
  final String headline;
  final String blindMessage;
  final String missingLean;
  final List<AlternativeFrame> otherFrames;

  const BlindspotCard({
    required super.id,
    required super.topic,
    required super.factCheck,
    required super.readers,
    required super.likes,
    required super.comments,
    required super.shares,
    required super.leaning,
    required super.outlets,
    required this.headline,
    required this.blindMessage,
    required this.missingLean,
    required this.otherFrames,
  });

  @override
  CardType get type => CardType.blindspot;

  @override
  List<Object?> get props => [id, headline];
}

// ── Split (3 sides) ───────────────────────────────────────────────────────────

class SidePerspective extends Equatable {
  final String side;
  final String outlet;
  final String frame;

  const SidePerspective({
    required this.side,
    required this.outlet,
    required this.frame,
  });

  @override
  List<Object?> get props => [side, outlet, frame];
}

class SplitCard extends ReelCard {
  final String headline;
  final List<SidePerspective> sides;

  const SplitCard({
    required super.id,
    required super.topic,
    required super.factCheck,
    required super.readers,
    required super.likes,
    required super.comments,
    required super.shares,
    required super.leaning,
    required super.outlets,
    required this.headline,
    required this.sides,
  });

  @override
  CardType get type => CardType.split;

  @override
  List<Object?> get props => [id, headline];
}

// ── Sentiment ─────────────────────────────────────────────────────────────────

class SentimentCard extends ReelCard {
  final String personName;
  final String personRole;
  final String personInitials;
  final String prompt;
  final int positive;
  final int neutral;
  final int negative;
  final List<double> sparkData;
  final String driver;

  const SentimentCard({
    required super.id,
    required super.topic,
    required super.factCheck,
    required super.readers,
    required super.likes,
    required super.comments,
    required super.shares,
    required super.leaning,
    required super.outlets,
    required this.personName,
    required this.personRole,
    required this.personInitials,
    required this.prompt,
    required this.positive,
    required this.neutral,
    required this.negative,
    required this.sparkData,
    required this.driver,
  });

  @override
  CardType get type => CardType.sentiment;

  @override
  List<Object?> get props => [id, personName];
}

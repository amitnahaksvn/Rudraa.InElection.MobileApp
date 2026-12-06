import '../data/pulse_event.dart';
import 'package:flutter/material.dart';

// Placeholder content for the Spotlight page until the server provides it.
// The artwork in assets/spotlight/ is cut from the design mockup.

const spotlightFilters = [
  (Icons.star_rounded, 'All'),
  (Icons.calendar_today_outlined, 'Upcoming'),
  (Icons.local_fire_department_rounded, 'Trending'),
  (Icons.language, 'Global'),
  (Icons.emoji_events_rounded, 'Sports'),
];

class SpotlightSlide {
  final String kicker, title, text, action;
  final DateTime date;
  final String? image;
  final List<Color> colors;
  const SpotlightSlide(
    this.kicker,
    this.title,
    this.text,
    this.action,
    this.date, {
    this.image,
    this.colors = const [Color(0xFF2A1B5C), Color(0xFF0D1830)],
  });
}

final spotlightSlides = [
  SpotlightSlide(
    'Hello,',
    '2027!',
    'New Year. New Dreams.\nA Brighter Tomorrow.',
    'Explore Celebration',
    DateTime(2027, 1, 1),
    image: 'assets/spotlight/new_year.jpg',
  ),
  SpotlightSlide(
    'Happy',
    'Christmas!',
    'Lights, carols and\ntime together.',
    'Explore Celebration',
    DateTime(2026, 12, 25),
    colors: const [Color(0xFF14532D), Color(0xFF0D1830)],
  ),
  SpotlightSlide(
    'Celebrate',
    'Republic Day',
    'The day India’s\nConstitution took effect.',
    'Explore the Day',
    DateTime(2027, 1, 26),
    colors: const [Color(0xFF9A4A0C), Color(0xFF0F4C2E)],
  ),
];

class SpotlightEvent {
  final String title, dateLabel, place, image;
  final Set<String> tags;
  const SpotlightEvent(
    this.title,
    this.dateLabel,
    this.place,
    this.image, [
    this.tags = const {},
  ]);
}

const upcomingEvents = [
  SpotlightEvent(
    'Christmas Day',
    'Dec 25',
    'Global',
    'assets/spotlight/christmas.jpg',
    {'Global', 'Trending'},
  ),
  SpotlightEvent(
    'Republic Day',
    'Jan 26',
    'India',
    'assets/spotlight/republic.jpg',
  ),
  SpotlightEvent(
    'Valentine’s Day',
    'Feb 14',
    'Global',
    'assets/spotlight/valentine.jpg',
    {'Global'},
  ),
];

class SpotlightCategory {
  final IconData icon;
  final String title, subtitle;
  final Color color;
  const SpotlightCategory(this.icon, this.title, this.subtitle, this.color);
}

const spotlightCategories = [
  SpotlightCategory(
    Icons.celebration_rounded,
    'Festivals & Celebrations',
    'From Diwali to Christmas',
    Color(0xFFA855F7),
  ),
  SpotlightCategory(
    Icons.movie_rounded,
    'Entertainment',
    'Movies, Music & More',
    Color(0xFF22D3C5),
  ),
  SpotlightCategory(
    Icons.account_balance_rounded,
    'National Events',
    'Days that define nations',
    Color(0xFFF5B83D),
  ),
  SpotlightCategory(
    Icons.emoji_events_rounded,
    'Sports & Culture',
    'Games, Awards & Beyond',
    Color(0xFFF43F73),
  ),
];

const pulseTopics = [
  (Icons.how_to_vote_rounded, 'Elections', Color(0xFFE879F9)),
  (Icons.calendar_month_rounded, 'Upcoming', Color(0xFF35E7F2)),
  (Icons.sensors_rounded, 'Ongoing', Color(0xFFFBBF24)),
  (Icons.bar_chart_rounded, 'Results', Color(0xFF4ADE80)),
  (Icons.groups_rounded, 'Summits', Color(0xFFA78BFA)),
  (Icons.description_rounded, 'Reports', Color(0xFF60A5FA)),
];

class WatchItem {
  final String image, title, when, status;
  final Color color;

  /// The server's event behind the card.
  final PulseEvent? event;
  const WatchItem(
    this.image,
    this.title,
    this.when,
    this.status,
    this.color, {
    this.event,
  });
}

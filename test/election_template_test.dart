import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/pulse/data/election_outlook.dart';
import 'package:in_election/features/pulse/data/election_template.dart';

void main() {
  test('A file with no template keeps the usual wording', () {
    final t = ElectionOutlook.parse('{}').template;
    expect(t.stateName, isNull);
    expect(t.keyImpacts, isEmpty);
    expect(t.text('sections.explore.title', 'Explore'), 'Explore');
    expect(t.pageTitle('seats', 'Goa', '{state} seats'), 'Goa seats');
    expect(t.hidden('tiles.polls'), isFalse);
  });

  test('A template changes only what it names', () {
    final t = ElectionOutlook.parse('''{"template": {
      "stateName": "UP",
      "keyImpacts": ["Critical", "high"],
      "pages": {"seats": "{state} constituencies"},
      "sections": {"milestones": {"hidden": true},
                   "explore": {"title": "Dig in"}},
      "tiles": {"seats": {"caption": "Constituencies"},
                "polls": {"hidden": true}}}}''').template;
    expect(t.stateName, 'UP');
    expect(t.keyImpacts, {'critical', 'high'});
    expect(t.pageTitle('seats', 'UP', '{state} seats'), 'UP constituencies');
    expect(t.pageTitle('results', 'UP', '{state} results'), 'UP results');
    expect(t.hidden('sections.milestones'), isTrue);
    expect(t.hidden('sections.explore'), isFalse);
    expect(t.text('sections.explore.title', 'Explore'), 'Dig in');
    expect(t.hidden('tiles.polls'), isTrue);
    expect(t.text('tiles.seats.caption', 'Seats'), 'Constituencies');
  });

  test('A malformed template falls back instead of failing', () {
    final t = ElectionTemplate.fromJson({
      'keyImpacts': 'critical',
      'tiles': {'seats': 'none'},
      'sections': 5,
    });
    expect(t.keyImpacts, isEmpty);
    expect(t.hidden('sections.explore'), isFalse);
  });
}

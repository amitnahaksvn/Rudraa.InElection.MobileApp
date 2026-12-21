import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/pulse/data/pulse_event.dart';

void main() {
  test('An event keeps its own picture wherever it is listed', () {
    const own = PulseEvent(
      incidentId: 'a',
      name: 'A',
      status: 'Upcoming',
      imageUrl: 'https://example.com/a.jpg',
    );
    const bare = PulseEvent(incidentId: 'b', name: 'B', status: 'Upcoming');
    expect(own.picture, 'https://example.com/a.jpg');
    expect(bare.picture, endsWith('/IncidentImage/b.jpg'));
  });

  test('A picture is used from its own address, stored or not', () {
    const stored = '$kImageBase/RSSFeed/a.webp';
    expect(pulsePhoto(stored), stored);
    const other = 'https://example.com/a.jpg';
    expect(pulsePhoto(other), other);
  });
}

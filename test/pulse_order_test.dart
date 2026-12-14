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

  test('A stored picture is asked for small; another address is left alone', () {
    const images = 'https://x.supabase.co/storage/v1/object/public/images';
    const event = '$images/IncidentImage/a.jpg';
    expect(pulsePhoto(event), '$images/IncidentImage/small/a.jpg');
    expect(pulsePhoto(pulsePhoto(event)), pulsePhoto(event));

    const stored = '$images/RSSFeed/a.webp';
    expect(
      pulsePhoto(stored),
      'https://x.supabase.co/storage/v1/render/image/public/images/RSSFeed/a.webp'
      '?width=800&quality=70&resize=contain',
    );
    const other = 'https://example.com/a.jpg';
    expect(pulsePhoto(other), other);
    expect(pulsePhoto(pulsePhoto(stored)), pulsePhoto(stored));
  });
}

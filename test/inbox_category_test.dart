import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/notifications/data/inbox_category.dart';
import 'package:in_election/features/notifications/data/notification_inbox.dart';

InboxItem _item(String title, {List<String> tags = const []}) =>
    InboxItem.fromJson({
      'id': 1,
      'kind': 'top',
      'title': title,
      'link': 'civix://article/a',
      'article': {'id': 'a', 'title': title, 'tags': tags},
    });

void main() {
  test('A story is filed by its headline and its tags', () {
    expect(
      inboxCategories(_item('Supreme Court orders Bengaluru poll schedule')),
      containsAll([InboxCategory.courts, InboxCategory.elections]),
    );
    expect(
      inboxCategories(_item('A new plan', tags: ['upelection2027'])),
      contains(InboxCategory.elections),
    );
    expect(
      inboxCategories(_item('Trade talks with the US resume')),
      containsAll([InboxCategory.economy, InboxCategory.world]),
    );
  });

  test('"us" the word is not the country', () {
    expect(
      inboxCategories(_item('The film that moved us')),
      isNot(contains(InboxCategory.world)),
    );
  });
}

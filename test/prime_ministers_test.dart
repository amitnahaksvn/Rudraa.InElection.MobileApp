import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/features/map/data/prime_ministers.dart';

void main() {
  // The Prime Ministers to show for each Lok Sabha, as specified.
  const expected = <int, List<String>>{
    1951: ['Jawaharlal Nehru'],
    1957: ['Jawaharlal Nehru'],
    1962: ['Jawaharlal Nehru', 'Lal Bahadur Shastri', 'Gulzarilal Nanda'],
    1967: ['Indira Gandhi'],
    1971: ['Indira Gandhi'],
    1977: ['Morarji Desai', 'Charan Singh'],
    1980: ['Indira Gandhi'],
    1984: ['Rajiv Gandhi'],
    1989: ['Rajiv Gandhi', 'V. P. Singh', 'Chandra Shekhar'],
    1991: ['Chandra Shekhar', 'P. V. Narasimha Rao'],
    1996: [
      'P. V. Narasimha Rao',
      'Atal Bihari Vajpayee',
      'H. D. Deve Gowda',
      'I. K. Gujral',
    ],
    1998: ['Atal Bihari Vajpayee'],
    1999: ['Atal Bihari Vajpayee'],
    2004: ['Atal Bihari Vajpayee', 'Manmohan Singh'],
    2009: ['Manmohan Singh'],
    2014: ['Manmohan Singh', 'Narendra Modi'],
    2019: ['Narendra Modi'],
    2024: ['Narendra Modi'],
  };

  test('each Lok Sabha lists its Prime Ministers, in order', () {
    for (final entry in expected.entries) {
      expect(
        primeMinistersOfLokSabha(entry.key).map((t) => t.name).toList(),
        entry.value,
        reason: '${entry.key}',
      );
    }
  });

  test('the year card shows the Prime Minister the election returned', () {
    const lead = {
      1951: 'Jawaharlal Nehru',
      1977: 'Morarji Desai',
      1989: 'V. P. Singh',
      1991: 'P. V. Narasimha Rao',
      1996: 'Atal Bihari Vajpayee',
      2004: 'Manmohan Singh',
      2014: 'Narendra Modi',
      2024: 'Narendra Modi',
    };
    for (final entry in lead.entries) {
      expect(
        leadPrimeMinister(entry.key)?.name,
        entry.value,
        reason: '${entry.key}',
      );
    }
  });

  test('a returning Prime Minister shows the term of that Lok Sabha', () {
    expect(primeMinistersOfLokSabha(1971).single.start.year, 1966);
    expect(primeMinistersOfLokSabha(1980).single.start.year, 1980);
    expect(primeMinistersOfLokSabha(1996)[1].start.year, 1996);
    expect(primeMinistersOfLokSabha(1999).single.start.year, 1998);
  });
}

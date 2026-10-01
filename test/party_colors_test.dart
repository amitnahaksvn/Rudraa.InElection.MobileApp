import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:in_election/core/theme/party_colors.dart';

void main() {
  const none = Color(0xFF000000);
  Color of(String text) => partyBrandColor(text, fallback: none);

  test('a party takes the colour its description names first', () {
    // The Samajwadi Party, as the API describes it.
    expect(of('Red and Green'), of('Red'));
    expect(of('Blue, white and green'), of('Blue'));
    expect(of('Red and Black'), of('Red'));
  });

  test('a more specific colour is not mistaken for the plain one', () {
    expect(of('Sky blue (customary)'), isNot(of('Blue')));
    expect(of('Sky blue (customary)'), of('Sky blue'));
  });

  test('an unrecognised description falls back', () {
    expect(of('Tricolour'), none);
    expect(partyBrandColor(null, fallback: none), none);
  });
}

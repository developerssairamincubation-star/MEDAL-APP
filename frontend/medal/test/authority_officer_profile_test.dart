import 'package:flutter_test/flutter_test.dart';
import 'package:medal/modules/authority/models/authority_models.dart';

void main() {
  test('officer details come from the signed-in account, never sample values', () {
    final officer = AuthorityProfileData.fromUser({
      'id': 7,
      'full_name': 'Yazhini R',
      'email': 'yazhini@example.gov.in',
      'phone': '9000000001',
      'designation': 'Sanitary Inspector',
      'department': 'Health',
      'jurisdiction': 'Ward 12',
      'is_verified': true,
    });
    expect(officer.legalName, 'Yazhini R');
    expect(officer.officialEmail, 'yazhini@example.gov.in');
    expect(officer.phone, '9000000001');
    expect(officer.designation, 'Sanitary Inspector');
    expect(officer.department, 'Health');
    expect(officer.jurisdiction, 'Ward 12');
    expect(officer.isVerified, isTrue);
    expect(officer.achievements, isEmpty);
    expect(officer.works, isEmpty);
  });

  test('missing account details stay empty instead of being filled in', () {
    final officer = AuthorityProfileData.fromUser({'full_name': 'Yazhini R', 'email': 'y@x.in'});
    expect(officer.phone, isEmpty);
    expect(officer.designation, isEmpty);
    expect(officer.department, isEmpty);
    expect(officer.jurisdiction, isEmpty);
    expect(officer.isVerified, isFalse);
  });

  test('without a signed-in account there is no sample officer', () {
    final officer = MockAuthorityRepository.currentOfficer;
    expect(officer.legalName, isNot(contains('Lawrence')));
    expect(MockAuthorityRepository.notifications, isEmpty);
  });
}

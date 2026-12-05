import '../../../core/models/contact.dart';
import '../../../core/network/api_client.dart';

/// Talks to `/api/v1/contacts`.
class ContactRepository {
  ContactRepository(this._api);

  final ApiClient _api;

  Future<List<EmergencyContact>> list() async {
    final data = await _api.get('/contacts') as List<dynamic>;
    return data
        .whereType<Map<String, dynamic>>()
        .map(EmergencyContact.fromJson)
        .toList(growable: false);
  }

  Future<EmergencyContact> create(EmergencyContact contact) async {
    final data = await _api.post('/contacts', data: contact.toUpsertJson())
        as Map<String, dynamic>;
    return EmergencyContact.fromJson(data);
  }

  Future<EmergencyContact> update(EmergencyContact contact) async {
    final data =
        await _api.put('/contacts/${contact.id}', data: contact.toUpsertJson())
            as Map<String, dynamic>;
    return EmergencyContact.fromJson(data);
  }

  Future<void> delete(String id) => _api.delete('/contacts/$id');

  Future<List<EmergencyContact>> reorder(List<String> orderedIds) async {
    final data = await _api.put('/contacts/order', data: {'orderedIds': orderedIds})
        as List<dynamic>;
    return data
        .whereType<Map<String, dynamic>>()
        .map(EmergencyContact.fromJson)
        .toList(growable: false);
  }

  Future<ContactTestResult> test(String id) async {
    final data = await _api.post('/contacts/$id/test') as Map<String, dynamic>;
    return ContactTestResult.fromJson(data);
  }
}

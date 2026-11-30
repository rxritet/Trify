import 'dart:async';
import 'dart:convert';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'planner_repository.dart';

/// Mirrors one user's planner locally and in their private Firestore document.
///
/// Local persistence keeps the app usable without a network connection. The
/// Firestore copy is restored after sign-in and updated after every change.
class CloudPlannerStore implements PlannerStore {
  CloudPlannerStore({
    required this.ownerId,
    required this.localStore,
    FirebaseFirestore? firestore,
  }) : _document = (firestore ?? FirebaseFirestore.instance)
           .collection('users')
           .doc(ownerId)
           .collection('planner')
           .doc('state'),
       _preferences = SharedPreferencesAsync();

  final String ownerId;
  final PlannerStore localStore;
  final DocumentReference<Map<String, dynamic>> _document;
  final SharedPreferencesAsync _preferences;
  String get _pendingKey => 'trify_cloud_pending_$ownerId';
  Future<void> _syncQueue = Future.value();

  @override
  Future<PlannerSnapshot?> load() async {
    final local = await localStore.load();
    try {
      if (local != null && await _preferences.getBool(_pendingKey) == true) {
        await _writeRemote(local);
        await _preferences.remove(_pendingKey);
        return local;
      }
      final remote = await _document.get().timeout(const Duration(seconds: 8));
      final data = remote.data();
      if (data == null || data['ownerId'] != ownerId) return local;
      final planner = data['planner'];
      if (planner is! Map<String, dynamic>) return local;
      final snapshot = PlannerRepository.snapshotFromJson(planner);
      if (local != null &&
          local.customPlaces.isNotEmpty &&
          snapshot.customPlaces.isEmpty) {
        await save(local);
        return local;
      }
      await localStore.save(snapshot);
      return snapshot;
    } on FirebaseException {
      return local;
    } on TimeoutException {
      return local;
    }
  }

  @override
  Future<void> save(PlannerSnapshot snapshot) async {
    await _preferences.setBool(_pendingKey, true);
    await localStore.save(snapshot);
    _syncQueue = _syncQueue.then((_) => _syncLatest());
  }

  Future<void> _syncLatest() async {
    try {
      final snapshot = await localStore.load();
      if (snapshot == null) return;
      await _writeRemote(snapshot);
      final latest = await localStore.load();
      if (latest != null &&
          jsonEncode(PlannerRepository.snapshotToJson(latest)) ==
              jsonEncode(PlannerRepository.snapshotToJson(snapshot))) {
        await _preferences.remove(_pendingKey);
      }
    } on FirebaseException {
      // The local copy remains the offline fallback; the next change retries.
    } on TimeoutException {
      // The local copy remains available while the network is unreachable.
    } catch (_) {
      // Keep the pending marker for a later retry.
    }
  }

  Future<void> _writeRemote(PlannerSnapshot snapshot) => _document
      .set({
        'ownerId': ownerId,
        'planner': PlannerRepository.snapshotToJson(snapshot),
        'updatedAt': FieldValue.serverTimestamp(),
      })
      .timeout(const Duration(seconds: 8));
}

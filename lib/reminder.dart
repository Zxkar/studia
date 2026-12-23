import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_messaging/firebase_messaging.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

Future<bool> verifyDevice(RemoteMessage m) async {
  final d = m.data;
  if (d['kind'] != 'studia-verify') return false;
  try {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null || uid != d['uid']) return true;
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    final id = prefs.getString('device');
    if (id == null ||
        d['device'] != id ||
        prefs.getBool('notify:$uid') != true) {
      return true;
    }
    final nonce = d['nonce'];
    if (nonce is! String || !RegExp(r'^[0-9a-f]{48}$').hasMatch(nonce)) {
      return true;
    }
    final ref = FirebaseFirestore.instance
        .collection('users')
        .doc(uid)
        .collection('devices')
        .doc(id);
    // ignore: deprecated_member_use
    final token = await FirebaseMessaging.instance.getToken();
    if (token == null) return true;
    await FirebaseFirestore.instance.runTransaction<void>((tx) async {
      final current = (await tx.get(ref)).data();
      if (current?['enabled'] == true &&
          current?['token'] == token &&
          current?['uid'] == uid) {
        tx.update(ref, {'answer': nonce});
      }
    });
  } catch (_) {
    return true;
  }
  return true;
}

@pragma('vm:entry-point')
Future<void> backgroundReminder(RemoteMessage m) async {
  if (m.data['kind'] != 'studia-verify') return;
  await Firebase.initializeApp();
  await verifyDevice(m);
}

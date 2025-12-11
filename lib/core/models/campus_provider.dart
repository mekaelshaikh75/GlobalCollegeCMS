import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../core/services/sb.dart';
import '../../core/models/campus.dart';

final campusListProvider = FutureProvider<List<Campus>>((ref) async {
  final res = await SB.I.from('campus').select('id,name,type').order('name');
  return (res as List).map((e) => Campus.fromMap(e as Map<String, dynamic>)).toList();
});

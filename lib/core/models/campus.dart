class Campus {
  final String id;
  final String name;
  final String type; // 'School' | 'Academy'
  Campus({required this.id, required this.name, required this.type});

  factory Campus.fromMap(Map<String, dynamic> m) =>
      Campus(id: m['id'] as String, name: m['name'] as String, type: m['type'] as String);
}

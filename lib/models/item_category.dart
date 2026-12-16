class ItemCategory {
  const ItemCategory({
    required this.id,
    required this.name,
    this.isUrgent = false,
  });

  final int id;
  final String name;
  final bool isUrgent;

  factory ItemCategory.fromJson(Map<String, dynamic> json) {
    return ItemCategory(
      id: (json['id'] as num).toInt(),
      name: json['name'] as String? ?? '',
      isUrgent: json['is_urgent'] as bool? ?? false,
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'is_urgent': isUrgent,
      };

  @override
  bool operator ==(Object other) =>
      identical(this, other) || (other is ItemCategory && other.id == id);

  @override
  int get hashCode => id.hashCode;
}

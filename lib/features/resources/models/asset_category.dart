class AssetCategory {
  final String id;
  final String name;
  final String? description;

  const AssetCategory({required this.id, required this.name, this.description});

  factory AssetCategory.fromJson(Map<String, dynamic> json) => AssetCategory(
        id: json['asset_category_id'] as String,
        name: json['name'] as String,
        description: json['description'] as String?,
      );

  Map<String, dynamic> toJson() => {
        'asset_category_id': id,
        'name': name,
        'description': description,
      };
}

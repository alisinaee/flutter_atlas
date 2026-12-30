class User {
  User(this.name);
  factory User.fromJson(Map<String, dynamic> json) => User(json['name'] as String);

  final String name;

  Map<String, dynamic> toJson() => {'name': name};
}

/// Project classes with the same names, without the package.
class HydratedMixin {}

class Draft with HydratedMixin {
  Map<String, dynamic> toJson(int state) => {};
  int fromJson(Map<String, dynamic> json) => 0;
}

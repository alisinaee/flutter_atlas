import 'package:signals_flutter/signals_flutter.dart';

final counter = signal(0);
final doubled = computed(() => counter.value * 2);
final stop = effect(() => print(doubled.value));

void reset() => counter.value = 0;

class CartStore {
  final items = signal<int>(0);

  void addItem() {
    items.value++;
  }
}

/// A project `Store`, without the package.
class Store<T> {
  Store(this.state);

  final T state;

  void dispatch(Object action) {}
}

void useOwn() {
  final Store<String> store = Store<String>('');
  store.dispatch('x');
}

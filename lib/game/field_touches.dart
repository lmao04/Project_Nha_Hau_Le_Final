class FieldTouches {
  final Set<int> _down = <int>{};

  int get count => _down.length;

  bool get isMoreThanOne => _down.length > 1;

  void press(int pointerId) => _down.add(pointerId);

  void lift(int pointerId) => _down.remove(pointerId);

  void clear() => _down.clear();
}

/// Status muat data untuk setiap layar (PRD bagian 9: setiap layar punya
/// state loading, kosong, dan error).
enum LoadState {
  /// Belum pernah dimuat.
  idle,
  loading,
  ready,
  error;

  bool get isLoading => this == LoadState.loading;
}

/// Data yang dimuat terpisah (per circle, per tantangan, dll.) beserta
/// status muatnya. [value] lama tetap disimpan saat memuat ulang/gagal agar
/// layar tidak berkedip.
class Loadable<T> {
  const Loadable({this.value, this.state = LoadState.idle, this.error});

  final T? value;
  final LoadState state;
  final String? error;

  Loadable<T> loading() => Loadable(value: value, state: LoadState.loading);

  Loadable<T> failed(String message) =>
      Loadable(value: value, state: LoadState.error, error: message);
}

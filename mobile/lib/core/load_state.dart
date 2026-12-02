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

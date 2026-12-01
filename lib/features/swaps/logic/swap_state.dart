part of 'swap_cubit.dart';

typedef SwapPair = Map<String, dynamic>;

enum SwapErrorKind { loadFailed, applyFailed }

@freezed
abstract class SwapState with _$SwapState {
  const factory SwapState({
    @Default(false) bool isLoading,
    @Default(<RawAlternative>[]) List<RawAlternative> rawAlternatives,
    @Default(<SwapPair>[]) List<SwapPair> swaps,
    @Default(<String>{}) Set<String> bookmarked,
    @Default(false) bool allFilteredOut,
    SwapErrorKind? errorKind,
    String? errorMsg,
  }) = _SwapState;
}

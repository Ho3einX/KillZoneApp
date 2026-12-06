import 'package:dio/dio.dart';
import 'package:material_ui/material_ui.dart';

import '../../core/network/api_exception.dart';
import '../../core/network/paginated.dart';
import 'buttons.dart';
import 'states.dart';

typedef PageFetcher<T> = Future<Paginated<T>> Function(int page, CancelToken cancelToken);

class PagedController<T> extends ChangeNotifier {
  PagedController(this._fetch);

  final PageFetcher<T> _fetch;
  final List<T> items = [];
  int _page = 0;
  bool _hasMore = true;
  bool _loading = false;
  Object? error;
  bool initialized = false;
  CancelToken? _cancel;
  int _generation = 0;

  bool get loading => _loading;
  bool get hasMore => _hasMore;
  bool get isEmpty => initialized && items.isEmpty && error == null;

  Future<void> refresh() async {
    _cancel?.cancel();
    _generation++;
    _page = 0;
    _hasMore = true;
    _loading = false;
    error = null;
    await loadMore(reset: true);
  }

  Future<void> loadMore({bool reset = false}) async {
    if (_loading || (!_hasMore && !reset)) return;
    final generation = _generation;
    final token = CancelToken();
    _cancel = token;
    _loading = true;
    if (!reset) error = null;
    notifyListeners();
    try {
      final result = await _fetch(_page + 1, token);
      if (generation != _generation) return;
      if (reset) items.clear();
      items.addAll(result.items);
      _page = result.page;
      _hasMore = result.hasMore;
      error = null;
    } on ApiException catch (e) {
      if (generation != _generation || e.kind == ApiErrorKind.cancelled) return;
      error = e;
    } finally {
      if (generation == _generation) {
        _loading = false;
        initialized = true;
        notifyListeners();
      }
    }
  }

  void replaceWhere(bool Function(T item) test, T replacement) {
    final index = items.indexWhere(test);
    if (index < 0) return;
    items[index] = replacement;
    notifyListeners();
  }

  void mutate(void Function(List<T> items) change) {
    change(items);
    notifyListeners();
  }

  @override
  void dispose() {
    _generation++;
    _cancel?.cancel();
    super.dispose();
  }
}

class PagedSliverList<T> extends StatefulWidget {
  const PagedSliverList({
    super.key,
    required this.controller,
    required this.itemBuilder,
    required this.empty,
    this.separator = 10,
    this.padding = const EdgeInsets.fromLTRB(16, 4, 16, 24),
    this.fillRemaining = true,
  });

  final PagedController<T> controller;
  final Widget Function(BuildContext context, T item, int index) itemBuilder;
  final Widget empty;
  final double separator;
  final EdgeInsetsGeometry padding;
  final bool fillRemaining;

  @override
  State<PagedSliverList<T>> createState() => _PagedSliverListState<T>();
}

class _PagedSliverListState<T> extends State<PagedSliverList<T>> {
  Widget _state(Widget child) => widget.fillRemaining
      ? SliverFillRemaining(hasScrollBody: false, child: Center(child: child))
      : SliverToBoxAdapter(child: child);

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: widget.controller,
      builder: (context, _) {
        final c = widget.controller;
        if (!c.initialized && c.items.isEmpty) {
          return _state(const LoadingView());
        }
        if (c.items.isEmpty && c.error != null) {
          return _state(ErrorView(error: c.error!, onRetry: c.refresh));
        }
        if (c.isEmpty) {
          return _state(widget.empty);
        }
        final footer = c.items.length;
        return SliverPadding(
          padding: widget.padding,
          sliver: SliverList.builder(
            itemCount: c.items.length + 1,
            itemBuilder: (context, index) {
              if (index == footer) return _Footer(controller: c);
              if (index >= c.items.length - 4 && c.hasMore && !c.loading && c.error == null) {
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  if (mounted) c.loadMore();
                });
              }
              return Padding(
                padding: EdgeInsets.only(bottom: widget.separator),
                child: widget.itemBuilder(context, c.items[index], index),
              );
            },
          ),
        );
      },
    );
  }
}

class _Footer<T> extends StatelessWidget {
  const _Footer({required this.controller});

  final PagedController<T> controller;

  @override
  Widget build(BuildContext context) {
    if (controller.loading) return const LoadingView(padding: EdgeInsets.all(16));
    if (controller.error != null) {
      return Padding(
        padding: const EdgeInsets.all(12),
        child: Column(
          children: [
            Text(errorMessage(controller.error!), textAlign: TextAlign.center),
            const SizedBox(height: 8),
            KzButton(
              label: 'تلاش دوباره',
              onPressed: controller.loadMore,
              variant: KzButtonVariant.glass,
              size: KzButtonSize.small,
              expand: false,
            ),
          ],
        ),
      );
    }
    return const SizedBox(height: 8);
  }
}

import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/locale_provider.dart';

/// A bottom-sheet picker with a debounced search box, for choosing one item
/// (a customer, a product, ...) out of a list that's too long to scroll
/// through comfortably or that the server only ever returns one page of at
/// a time. Reuses whatever [CustomerProvider]/[ProductProvider] search
/// method the caller already has - this widget doesn't know about either,
/// it just drives a search callback and rebuilds from [listenable] whenever
/// the provider's results change (including after the async search
/// resolves, not just on keystroke).
Future<T?> showSearchablePicker<T>({
  required BuildContext context,
  required String title,
  required String hintText,
  required Listenable listenable,
  required Future<void> Function(String query) onSearch,
  required List<T> Function() currentItems,
  required bool Function() isLoading,
  required String Function(T item) itemLabel,
  String Function(T item)? itemSubtitle,
  VoidCallback? onClear,
}) {
  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) => _SearchablePickerSheet<T>(
      title: title,
      hintText: hintText,
      listenable: listenable,
      onSearch: onSearch,
      currentItems: currentItems,
      isLoading: isLoading,
      itemLabel: itemLabel,
      itemSubtitle: itemSubtitle,
      onClear: onClear,
    ),
  );
}

/// The sheet's own State owns the search box's controller and debounce timer.
/// They used to be created in showSearchablePicker() and disposed in a
/// whenComplete() - which fires the instant the sheet is dismissed, while its
/// closing animation is still drawing the text field, so the field was
/// briefly using an already-disposed controller ("A TextEditingController was
/// used after being disposed", which then cascaded into layout/inherited-
/// widget assertion failures).
class _SearchablePickerSheet<T> extends StatefulWidget {
  final String title;
  final String hintText;
  final Listenable listenable;
  final Future<void> Function(String query) onSearch;
  final List<T> Function() currentItems;
  final bool Function() isLoading;
  final String Function(T item) itemLabel;
  final String Function(T item)? itemSubtitle;
  final VoidCallback? onClear;

  const _SearchablePickerSheet({
    required this.title,
    required this.hintText,
    required this.listenable,
    required this.onSearch,
    required this.currentItems,
    required this.isLoading,
    required this.itemLabel,
    this.itemSubtitle,
    this.onClear,
  });

  @override
  State<_SearchablePickerSheet<T>> createState() => _SearchablePickerSheetState<T>();
}

class _SearchablePickerSheetState<T> extends State<_SearchablePickerSheet<T>> {
  final _searchController = TextEditingController();
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => widget.onSearch(value));
  }

  void _clear() {
    _searchController.clear();
    _debounce?.cancel();
    widget.onSearch('');
    widget.onClear?.call();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();

    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: FractionallySizedBox(
        heightFactor: 0.82,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              margin: const EdgeInsets.only(top: 10),
              width: 40,
              height: 4,
              alignment: Alignment.center,
              decoration: BoxDecoration(
                color: Colors.grey.shade300,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
              child: Text(widget.title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
              child: TextField(
                controller: _searchController,
                autofocus: true,
                // Follows the app language - it used to be hard-wired to
                // right-to-left even when typing English.
                textDirection: loc.isEnglish ? TextDirection.ltr : TextDirection.rtl,
                decoration: InputDecoration(
                  hintText: widget.hintText,
                  prefixIcon: const Icon(Icons.search),
                  suffixIcon: _searchController.text.isEmpty
                      ? null
                      : IconButton(icon: const Icon(Icons.clear), onPressed: _clear),
                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                  contentPadding: const EdgeInsets.symmetric(vertical: 10),
                ),
                onChanged: _onChanged,
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: AnimatedBuilder(
                animation: widget.listenable,
                builder: (context, _) {
                  if (widget.isLoading()) {
                    return const Center(child: CircularProgressIndicator());
                  }
                  final items = widget.currentItems();
                  if (items.isEmpty) {
                    return Center(
                      child: Padding(
                        padding: const EdgeInsets.all(24),
                        child: Text(
                          loc.t('picker_no_results'),
                          style: TextStyle(color: Colors.grey.shade600),
                        ),
                      ),
                    );
                  }
                  return ListView.separated(
                    itemCount: items.length,
                    separatorBuilder: (_, _) => const Divider(height: 1),
                    itemBuilder: (context, index) {
                      final item = items[index];
                      return ListTile(
                        title: Text(widget.itemLabel(item)),
                        subtitle: widget.itemSubtitle != null ? Text(widget.itemSubtitle!(item)) : null,
                        onTap: () => Navigator.pop(context, item),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }
}

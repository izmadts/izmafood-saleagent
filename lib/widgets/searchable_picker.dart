import 'dart:async';
import 'package:flutter/material.dart';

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
  final searchController = TextEditingController();
  Timer? debounce;

  return showModalBottomSheet<T>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    builder: (sheetContext) {
      return Padding(
        padding: EdgeInsets.only(bottom: MediaQuery.of(sheetContext).viewInsets.bottom),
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
                child: Text(title, style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
                child: StatefulBuilder(
                  builder: (fieldContext, setFieldState) {
                    return TextField(
                      controller: searchController,
                      autofocus: true,
                      textDirection: TextDirection.rtl,
                      decoration: InputDecoration(
                        hintText: hintText,
                        prefixIcon: const Icon(Icons.search),
                        suffixIcon: searchController.text.isEmpty
                            ? null
                            : IconButton(
                                icon: const Icon(Icons.clear),
                                onPressed: () {
                                  searchController.clear();
                                  debounce?.cancel();
                                  onSearch('');
                                  onClear?.call();
                                  setFieldState(() {});
                                },
                              ),
                        border: OutlineInputBorder(borderRadius: BorderRadius.circular(10)),
                        contentPadding: const EdgeInsets.symmetric(vertical: 10),
                      ),
                      onChanged: (value) {
                        setFieldState(() {});
                        debounce?.cancel();
                        debounce = Timer(const Duration(milliseconds: 350), () => onSearch(value));
                      },
                    );
                  },
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: AnimatedBuilder(
                  animation: listenable,
                  builder: (context, _) {
                    if (isLoading()) {
                      return const Center(child: CircularProgressIndicator());
                    }
                    final items = currentItems();
                    if (items.isEmpty) {
                      return Center(
                        child: Padding(
                          padding: const EdgeInsets.all(24),
                          child: Text(
                            'کوئی نتیجہ نہیں ملا',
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
                          title: Text(itemLabel(item)),
                          subtitle: itemSubtitle != null ? Text(itemSubtitle(item)) : null,
                          onTap: () => Navigator.pop(sheetContext, item),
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
    },
  ).whenComplete(() {
    debounce?.cancel();
    searchController.dispose();
  });
}

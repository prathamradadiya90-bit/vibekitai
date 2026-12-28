import '../../core/widgets/workspace_title.dart';
import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/providers/app_providers.dart';
import '../../core/services/share_service.dart';
import '../../core/widgets/app_bottom_nav.dart';
import '../../core/widgets/dribbble_widgets.dart';
import '../../core/widgets/loading_shimmer.dart';
import '../../core/widgets/motion_widgets.dart';
import '../../models/history_item.dart';

class HistoryScreen extends ConsumerStatefulWidget {
  const HistoryScreen({super.key});

  @override
  ConsumerState<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends ConsumerState<HistoryScreen> {
  final TextEditingController _searchController = TextEditingController();
  String _selectedFilter = 'all'; // all, reply, caption, card, favorites
  List<HistoryItem> _items = [];
  bool _isLoading = true;

  final List<Map<String, String>> _filterTabs = [
    {'id': 'all', 'label': 'All'},
    {'id': 'favorites', 'label': 'Favorites'},
    {'id': 'reply', 'label': 'Replies'},
    {'id': 'vibe_check', 'label': 'Vibe Checks'},
    {'id': 'caption', 'label': 'Captions'},
    {'id': 'bio', 'label': 'Bios'},
    {'id': 'card', 'label': 'Cards'},
  ];

  final _timeFormat = DateFormat('MMM d, h:mm a');
  final _dateFormat = DateFormat('MMM d, y');
  final Map<String, Uint8List> _thumbnailBytesCache = {};
  Timer? _debounceTimer;

  @override
  void initState() {
    super.initState();
    _loadItems();
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String _) {
    _currentLimit = 50;
    _debounceTimer?.cancel();
    _debounceTimer = Timer(const Duration(milliseconds: 300), () {
      if (mounted) _loadItems();
    });
  }

  int _searchRequestId = 0;
  int _currentLimit = 50;
  bool _hasMore = false;

  Future<void> _loadItems() async {
    _debounceTimer?.cancel();
    final currentRequestId = ++_searchRequestId;
    setState(() => _isLoading = true);
    final db = ref.read(localDatabaseProvider);

    final isFavoritesOnly = _selectedFilter == 'favorites';
    final typeFilter =
        (isFavoritesOnly || _selectedFilter == 'all') ? null : _selectedFilter;

    final query = _searchController.text.trim();
    final results = await db.getItems(
      type: typeFilter,
      onlyFavorites: isFavoritesOnly,
      query: query.isEmpty ? null : query,
      limit: _currentLimit + 1,
    );

    if (mounted && currentRequestId == _searchRequestId) {
      setState(() {
        _hasMore = results.length > _currentLimit;
        _items = results.take(_currentLimit).toList();
        _isLoading = false;
      });
    }
  }

  Future<void> _deleteItem(HistoryItem item) async {
    final db = ref.read(localDatabaseProvider);
    await db.deleteItem(item.id);
    _thumbnailBytesCache.remove(item.id);
    if (!mounted) return;
    ref.read(historyRevisionProvider.notifier).state++;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: const Text('Creation deleted'),
        duration: const Duration(seconds: 4),
        behavior: SnackBarBehavior.floating,
        action: SnackBarAction(
          label: 'Undo',
          onPressed: () async {
            await db.insertItem(item);
            if (mounted) ref.read(historyRevisionProvider.notifier).state++;
          },
        ),
      ),
    );
  }

  Future<void> _toggleFavorite(HistoryItem item) async {
    final db = ref.read(localDatabaseProvider);
    await db.toggleFavorite(item.id, !item.isFavorite);
    if (!mounted) return;
    ref.read(historyRevisionProvider.notifier).state++;
  }

  Future<void> _confirmClearAll() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear All History?'),
        content: const Text(
          'This will permanently delete all your saved creations and history on this device. This action cannot be undone.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: AppColors.error),
            child: const Text('Clear All'),
          ),
        ],
      ),
    );

    if (confirmed == true && mounted) {
      final db = ref.read(localDatabaseProvider);
      await db.clearAll();
      _thumbnailBytesCache.clear();
      if (mounted) {
        ref.read(historyRevisionProvider.notifier).state++;
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('All local history cleared.')),
        );
      }
    }
  }

  Future<void> _exportFilteredPlaybook() async {
    if (_items.isEmpty) return;
    HapticFeedback.lightImpact();
    final header = _selectedFilter == 'favorites'
        ? 'ReplyVibe AI — Saved Playbook (${_items.length} items)'
        : 'ReplyVibe AI — Exported Creations (${_items.length} items)';
    final buffer = StringBuffer('$header\n${'=' * header.length}\n\n');
    for (int i = 0; i < _items.length; i++) {
      final item = _items[i];
      buffer
          .writeln('${i + 1}. [${item.type.toUpperCase()} • ${item.category}]');
      buffer.writeln(item.content.trim());
      buffer.writeln();
    }
    await ShareService.shareText(buffer.toString().trim());
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    ref.listen<int>(historyRevisionProvider, (_, __) {
      if (mounted) _loadItems();
    });

    return AppNavigationScaffold(
      currentIndex: 3,
      body: SafeArea(
        child: Column(
          children: [
            DribbbleTopBar(
              showMenu: !AppNavigationScaffold.showsSidebar(context),
            ),
            SizedBox(
              height: 48,
              child: AppBar(
                primary: false,
                automaticallyImplyLeading: false,
                toolbarHeight: 48,
                title: const WorkspaceTitle('Library', Icons.bookmarks_rounded),
                actions: [
                  IconButton(
                    icon: const Icon(Icons.insights_rounded, size: 20),
                    tooltip: 'Your Vibe Insights',
                    onPressed: () => context.push('/insights'),
                  ),
                  if (_items.isNotEmpty) ...[
                    IconButton(
                      icon: const Icon(Icons.ios_share_rounded, size: 20),
                      tooltip: 'Export Filtered Playbook',
                      onPressed: _exportFilteredPlaybook,
                    ),
                    IconButton(
                      icon: const Icon(Icons.delete_sweep_outlined, size: 20),
                      tooltip: 'Clear All History',
                      onPressed: _confirmClearAll,
                    ),
                  ],
                ],
              ),
            ),
            // Search Input
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: TextField(
                controller: _searchController,
                decoration: InputDecoration(
                  hintText: 'Search your creations...',
                  prefixIcon: const Icon(Icons.search_rounded, size: 20),
                  suffixIcon: ValueListenableBuilder<TextEditingValue>(
                    valueListenable: _searchController,
                    builder: (context, value, _) => value.text.isEmpty
                        ? const SizedBox.shrink()
                        : IconButton(
                            icon: const Icon(Icons.clear, size: 18),
                            onPressed: () {
                              _searchController.clear();
                              _currentLimit = 50;
                              _loadItems();
                            },
                          ),
                  ),
                ),
                onChanged: _onSearchChanged,
              ),
            ),

            // Filter Tabs
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: _filterTabs.map((tab) {
                  final isSelected = _selectedFilter == tab['id'];
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: FilterChip(
                      label: Text(tab['label']!),
                      selected: isSelected,
                      onSelected: (val) {
                        setState(() {
                          _selectedFilter = tab['id']!;
                          _currentLimit = 50;
                        });
                        _loadItems();
                      },
                      selectedColor: context.activeInk,
                      checkmarkColor: context.activeOnInk,
                      backgroundColor: context.surfaceBg,
                      labelStyle: TextStyle(
                        color: isSelected
                            ? context.activeOnInk
                            : context.textSecondary,
                        fontWeight:
                            isSelected ? FontWeight.w600 : FontWeight.w500,
                        fontSize: 12,
                      ),
                      side: BorderSide(
                        color: isSelected
                            ? Colors.transparent
                            : (isDark
                                ? AppColors.borderDark
                                : AppColors.borderLight),
                      ),
                    ),
                  );
                }).toList(),
              ),
            ),

            const SizedBox(height: 8),

            // Content List
            Expanded(
              child: _isLoading
                  ? ListView(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 20, vertical: 12),
                      children: const [
                        ResultCardSkeleton(),
                        ResultCardSkeleton(),
                        ResultCardSkeleton(),
                        ResultCardSkeleton(),
                      ],
                    )
                  : _items.isEmpty
                      ? _buildEmptyState(isDark)
                      : ListView.separated(
                          physics: const BouncingScrollPhysics(),
                          padding: const EdgeInsets.symmetric(
                              horizontal: 20, vertical: 12),
                          itemCount: _items.length + (_hasMore ? 1 : 0),
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 12),
                          itemBuilder: (context, index) {
                            if (index >= _items.length) {
                              return Center(
                                child: TextButton.icon(
                                  onPressed: () {
                                    setState(() => _currentLimit += 50);
                                    _loadItems();
                                  },
                                  icon: const Icon(Icons.expand_more_rounded),
                                  label: const Text('Load Older Creations'),
                                ),
                              );
                            }
                            final item = _items[index];
                            final formattedDate =
                                _timeFormat.format(item.createdAt);

                            final typeIcon = item.type == 'reply'
                                ? Icons.chat_bubble_outline_rounded
                                : item.type == 'caption'
                                    ? Icons.auto_awesome_rounded
                                    : item.type == 'bio'
                                        ? Icons.badge_outlined
                                        : item.type == 'vibe_check'
                                            ? Icons
                                                .local_fire_department_rounded
                                            : Icons.brush_outlined;

                            final typeColor = item.type == 'reply'
                                ? (isDark
                                    ? AppColors.accentWarm
                                    : AppColors.primary)
                                : item.type == 'caption'
                                    ? AppColors.accent
                                    : item.type == 'bio'
                                        ? AppColors.sageGreen
                                        : item.type == 'vibe_check'
                                            ? AppColors.emberOrange
                                            : AppColors.accentPink;

                            final dateLabel = _dateGroupLabel(item.createdAt);
                            final showDateHeader = index == 0 ||
                                _dateGroupLabel(_items[index - 1].createdAt) !=
                                    dateLabel;
                            final cardThumb = _buildCardThumbnail(item);

                            return StaggeredEntrance(
                              key: ValueKey<String>('hist_${item.id}'),
                              index: index,
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (showDateHeader)
                                    Padding(
                                      padding: EdgeInsets.only(
                                          bottom: 8, top: index == 0 ? 0 : 6),
                                      child: Text(
                                        dateLabel,
                                        style: TextStyle(
                                          fontFamily: 'Outfit',
                                          fontSize: 13,
                                          fontWeight: FontWeight.w700,
                                          color: isDark
                                              ? AppColors.accentWarm
                                              : AppColors.primary,
                                        ),
                                      ),
                                    ),
                                  Container(
                                    padding: const EdgeInsets.all(16),
                                    decoration: BoxDecoration(
                                      color: context.surfaceBg,
                                      borderRadius: BorderRadius.circular(18),
                                      border: Border.all(
                                        color: isDark
                                            ? AppColors.borderDark
                                            : AppColors.borderLight,
                                      ),
                                    ),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Icon(typeIcon,
                                                size: 14, color: typeColor),
                                            const SizedBox(width: 6),
                                            Expanded(
                                              child: Text(
                                                item.category.toUpperCase(),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  fontWeight: FontWeight.bold,
                                                  color: typeColor,
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Flexible(
                                              child: Text(
                                                formattedDate,
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: isDark
                                                      ? AppColors.textMutedDark
                                                      : AppColors
                                                          .textSecondaryLight,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            if (cardThumb != null) ...[
                                              cardThumb,
                                              const SizedBox(width: 12),
                                            ],
                                            Expanded(
                                              child: Text(
                                                item.content,
                                                style: TextStyle(
                                                  fontSize: 14,
                                                  height: 1.4,
                                                  color: isDark
                                                      ? AppColors
                                                          .textPrimaryDark
                                                      : AppColors
                                                          .textPrimaryLight,
                                                ),
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        SizedBox(
                                          width: double.infinity,
                                          child: Wrap(
                                            alignment: WrapAlignment.end,
                                            spacing: 8,
                                            runSpacing: 4,
                                            children: [
                                              TactileScale(
                                                child: IconButton(
                                                  padding:
                                                      const EdgeInsets.all(6),
                                                  constraints:
                                                      const BoxConstraints(
                                                          minWidth: 32,
                                                          minHeight: 32),
                                                  icon: Icon(
                                                    item.isFavorite
                                                        ? Icons.favorite
                                                        : Icons
                                                            .favorite_border_rounded,
                                                    color: item.isFavorite
                                                        ? AppColors.accentPink
                                                        : (isDark
                                                            ? Colors.white38
                                                            : AppColors
                                                                .textSecondaryLight),
                                                    size: 18,
                                                  ),
                                                  tooltip: 'Favorite',
                                                  onPressed: () {
                                                    HapticFeedback
                                                        .selectionClick();
                                                    _toggleFavorite(item);
                                                  },
                                                ),
                                              ),
                                              TactileScale(
                                                child: IconButton(
                                                  padding:
                                                      const EdgeInsets.all(6),
                                                  constraints:
                                                      const BoxConstraints(
                                                          minWidth: 32,
                                                          minHeight: 32),
                                                  icon: Icon(Icons.copy_rounded,
                                                      size: 18,
                                                      color: isDark
                                                          ? Colors.white70
                                                          : AppColors
                                                              .textSecondaryLight),
                                                  tooltip: 'Copy',
                                                  onPressed: () => ShareService
                                                      .copyToClipboard(context,
                                                          item.content),
                                                ),
                                              ),
                                              TactileScale(
                                                child: IconButton(
                                                  padding:
                                                      const EdgeInsets.all(6),
                                                  constraints:
                                                      const BoxConstraints(
                                                          minWidth: 32,
                                                          minHeight: 32),
                                                  icon: Icon(
                                                      Icons.share_rounded,
                                                      size: 18,
                                                      color: isDark
                                                          ? Colors.white70
                                                          : AppColors
                                                              .textSecondaryLight),
                                                  tooltip: 'Share',
                                                  onPressed: () {
                                                    if (item.type == 'card' &&
                                                        item.extraData !=
                                                            null) {
                                                      ShareService.shareImage(
                                                          item.extraData!,
                                                          text: item.content);
                                                    } else {
                                                      ShareService.shareText(
                                                          item.content);
                                                    }
                                                  },
                                                ),
                                              ),
                                              TactileScale(
                                                child: IconButton(
                                                  padding:
                                                      const EdgeInsets.all(6),
                                                  constraints:
                                                      const BoxConstraints(
                                                          minWidth: 32,
                                                          minHeight: 32),
                                                  icon: Icon(
                                                    Icons.auto_fix_high_rounded,
                                                    size: 18,
                                                    color: isDark
                                                        ? Colors.white70
                                                        : AppColors
                                                            .textSecondaryLight,
                                                  ),
                                                  tooltip: 'Remix in Studio',
                                                  onPressed: () {
                                                    if (item.type == 'card') {
                                                      context.push(
                                                          '/card-maker?initialPrompt=${Uri.encodeComponent(item.content)}');
                                                    } else {
                                                      context.push(
                                                          '/studio?tab=${Uri.encodeQueryComponent(item.type)}&prompt=${Uri.encodeComponent(item.content)}');
                                                    }
                                                  },
                                                ),
                                              ),
                                              TactileScale(
                                                child: IconButton(
                                                  padding:
                                                      const EdgeInsets.all(6),
                                                  constraints:
                                                      const BoxConstraints(
                                                          minWidth: 32,
                                                          minHeight: 32),
                                                  icon: const Icon(
                                                      Icons
                                                          .delete_outline_rounded,
                                                      size: 18,
                                                      color: AppColors.error),
                                                  tooltip: 'Delete',
                                                  onPressed: () =>
                                                      _deleteItem(item),
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
            ),
          ],
        ),
      ),
    );
  }

  String _dateGroupLabel(DateTime dt) {
    final now = DateTime.now();
    final today = DateTime(now.year, now.month, now.day);
    final itemDay = DateTime(dt.year, dt.month, dt.day);
    final diff = today.difference(itemDay).inDays;
    if (diff == 0) return 'Today';
    if (diff == 1) return 'Yesterday';
    return _dateFormat.format(dt);
  }

  Widget? _buildCardThumbnail(HistoryItem item) {
    final raw = item.extraData;
    if (item.type != 'card' || raw == null || raw.isEmpty) return null;
    final pixels = (56 * MediaQuery.devicePixelRatioOf(context)).ceil();
    const prefix = 'data:image/png;base64,';
    if (raw.startsWith(prefix)) {
      try {
        final bytes = _thumbnailBytesCache.putIfAbsent(
          item.id,
          () => base64Decode(raw.substring(prefix.length)),
        );
        return ClipRRect(
          borderRadius: BorderRadius.circular(10),
          child: Image.memory(
            bytes,
            cacheWidth: pixels,
            width: 56,
            height: 56,
            fit: BoxFit.cover,
            gaplessPlayback: true,
            filterQuality: FilterQuality.low,
            errorBuilder: (_, __, ___) => const SizedBox.shrink(),
          ),
        );
      } catch (_) {
        return null;
      }
    }
    if (!kIsWeb && !raw.startsWith('web_export:')) {
      return ClipRRect(
        borderRadius: BorderRadius.circular(10),
        child: Image.file(
          File(raw),
          cacheWidth: pixels,
          width: 56,
          height: 56,
          fit: BoxFit.cover,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      );
    }
    return null;
  }

  Widget _buildEmptyState(bool isDark) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: context.surfaceCard,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: context.borderCol),
              ),
              child: Icon(Icons.bookmarks_rounded,
                  size: 34, color: context.editorialAccent),
            ),
            const SizedBox(height: 16),
            Text(
              'No creations found',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: isDark
                    ? AppColors.textPrimaryDark
                    : AppColors.textPrimaryLight,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              'Your generated replies, captions, and created cards will appear here.',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                color: isDark
                    ? AppColors.textSecondaryDark
                    : AppColors.textSecondaryLight,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

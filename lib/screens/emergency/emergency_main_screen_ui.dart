// lib/screens/emergency/emergency_main_screen_ui.dart
// ڕووکاری _EmergencyScreenState — لە emergency_main_screen.dart جیاکراوەتەوە

part of 'emergency_main_screen.dart';

extension _EmergencyScreenStateUi on _EmergencyScreenState {
  // ───────────────────────────────────────────────────────
  // AppBar
  // ───────────────────────────────────────────────────────
  Widget _buildAppBar(
      bool isDark,
      AsyncValue<List<EmergencyService>> servicesAsync,
      EmergencyFilter filter,
      ) {
    final count = servicesAsync.maybeWhen(
      data: (l) => l.length,
      orElse: () => 0,
    );

    return SliverPageBar(
      title: tr('ژمارەکانی فریاکەوتن'),
      subtitle: trf('{0} ژمارە', [AppLang.localDigits('$count')]),
      actions: [
        IconButton(
          icon: const Icon(Icons.refresh_rounded),
          onPressed: _refresh,
          tooltip: tr('نوێکردنەوە'),
        ),
      ],
    );
  }

  // ───────────────────────────────────────────────────────
  // Filters
  // ───────────────────────────────────────────────────────
  Widget _buildFilters(bool isDark, EmergencyFilter filter) {
    return FilterPillRow(
      children: [
        for (final cat in EmergencyCategories.all)
          FilterPill(
            label: tr(cat.getName('ku')),
            icon: cat.iconData,
            color: cat.key == 'all' ? null : cat.color,
            selected: filter.category == cat.key,
            onTap: () =>
                ref.read(emergencyFilterProvider.notifier).setCategory(cat.key),
          ),
      ],
    );
  }

  // ───────────────────────────────────────────────────────
  // Sort bar
  // ───────────────────────────────────────────────────────
  Widget _buildSortBar(bool isDark, EmergencyFilter filter) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
      child: Row(
        children: [
          Icon(
            Icons.sort_rounded,
            size: 16,
            color: isDark ? Colors.white54 : Colors.grey,
          ),
          const SizedBox(width: 8),
          ...EmergencySort.values.map((sort) {
            final selected = filter.sort == sort;
            return Padding(
              padding: const EdgeInsetsDirectional.only(end: 8),
              child: GestureDetector(
                onTap: () {
                  HapticFeedback.selectionClick();
                  ref.read(emergencyFilterProvider.notifier).setSort(sort);
                },
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  padding:
                  const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    color: selected
                        ? const Color(0xFF1976D2).withValues(alpha: 0.15)
                        : (isDark ? const Color(0xFF1A1A22) : Colors.white),
                    borderRadius: BorderRadius.circular(10),
                    border: Border.all(
                      color: selected
                          ? const Color(0xFF1976D2)
                          : Colors.transparent,
                    ),
                  ),
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        sort.icon,
                        size: 12,
                        color: selected
                            ? const Color(0xFF1976D2)
                            : (isDark ? Colors.white54 : Colors.grey),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        tr(sort.label),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w900,
                          color: selected
                              ? const Color(0xFF1976D2)
                              : (isDark ? Colors.white54 : Colors.grey.shade600),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          }),
        ],
      ),
    );
  }

  // ───────────────────────────────────────────────────────
  // Stats card
  // ───────────────────────────────────────────────────────
  Widget _buildStatsCard(
      bool isDark,
      EmergencyFilter filter,
      int count,
      Position? pos,
      ) {
    final hasPosition = pos != null;
    final sortIsDistance = filter.sort == EmergencySort.distance;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            colors: [
              const Color(0xFFDC3545).withValues(alpha: 0.15),
              const Color(0xFFE35D6A).withValues(alpha: 0.05),
            ],
          ),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: const Color(0xFFDC3545).withValues(alpha: 0.3),
            width: 1.5,
          ),
        ),
        child: Row(
          children: [
            Container(
              padding: const EdgeInsets.all(8),
              decoration: BoxDecoration(
                color: const Color(0xFFDC3545).withValues(alpha: 0.15),
                shape: BoxShape.circle,
              ),
              child: const Icon(
                Icons.phone_rounded,
                color: Color(0xFFDC3545),
                size: 18,
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    trf('{0} ژمارە بەردەستە', [AppLang.localDigits('$count')]),
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: isDark ? Colors.white : const Color(0xFF1A1A2E),
                    ),
                  ),
                  if (hasPosition && sortIsDistance)
                    Text(
                      tr('ڕیزکراوە بەپێی دووری لە شوێنەکەت'),
                      style: TextStyle(
                        fontSize: 12,
                        color: isDark ? Colors.white54 : Colors.grey.shade600,
                      ),
                    ),
                ],
              ),
            ),
            if (hasPosition)
              Container(
                padding:
                const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(
                  color: const Color(0xFF0C8466).withValues(alpha: 0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.my_location_rounded,
                        color: Color(0xFF0C8466), size: 11),
                    const SizedBox(width: 3),
                    Text(
                      tr('نزیک'),
                      style: const TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w900,
                        color: Color(0xFF0C8466),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }

  // ───────────────────────────────────────────────────────
  // Body
  // ───────────────────────────────────────────────────────
  Widget _buildBody(
      bool isDark,
      AsyncValue<List<EmergencyService>> servicesAsync,
      List<EmergencyRow> rows,
      EmergencyFilter filter,
      ) {
    // 1️⃣ Loading (initial)
    if (servicesAsync.isLoading && !servicesAsync.hasValue) {
      return const SliverFillRemaining(
        hasScrollBody: false,
        child: Center(
          child: CircularProgressIndicator(color: Color(0xFFDC3545)),
        ),
      );
    }

    // 2️⃣ Error
    if (servicesAsync.hasError && !servicesAsync.hasValue) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: _buildError(isDark, servicesAsync.error!),
      );
    }

    // 3️⃣ Empty
    if (rows.isEmpty) {
      return SliverFillRemaining(
        hasScrollBody: false,
        child: _buildEmpty(isDark, filter),
      );
    }

    // 4️⃣ List
    return SliverPadding(
      padding: EdgeInsets.fromLTRB(
        16,
        12,
        16,
        40 + MediaQuery.of(context).padding.bottom,
      ),
      sliver: SliverList.builder(
        itemCount: rows.length,
        itemBuilder: (context, i) {
          final row = rows[i];
          final card = _EmergencyCard(
            key: ValueKey('svc-${row.service.id ?? row.service.phone}-$i'),
            row: row,
            isDark: isDark,
            pulse: _pulseController,
            pulseValue: _pulseAnimation,
            entry: _entryAnimation,
            index: i,
            onCall: () => _call(row.service.phone),
            onDirections: () => _openDirections(row.service),
            onShare: () => _share(row.service),
            onCopied: (msg) => _copyAndToast(msg, msg),
          );
          return RepaintBoundary(child: card);
        },
      ),
    );
  }

  Widget _buildError(bool isDark, Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            const Icon(Icons.error_outline_rounded,
                size: 60, color: Color(0xFFDC3545)),
            const SizedBox(height: 16),
            Text(
              tr('هەڵە لە بارکردنی داتا'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: isDark ? Colors.white : const Color(0xFF1A1A2E),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.white54 : Colors.grey.shade600,
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded),
              label: Text(tr('دووبارە هەوڵ بدە')),
              style: FilledButton.styleFrom(
                backgroundColor: const Color(0xFFDC3545),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildEmpty(bool isDark, EmergencyFilter filter) {
    final searching = filter.search.isNotEmpty;
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(40),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            AnimatedBuilder(
              animation: _pulseController,
              builder: (_, __) => Transform.scale(
                scale: _pulseAnimation.value,
                child: Container(
                  padding: const EdgeInsets.all(28),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    gradient: RadialGradient(
                      colors: [
                        const Color(0xFFDC3545).withValues(alpha: 0.2),
                        const Color(0xFFDC3545).withValues(alpha: 0.02),
                      ],
                    ),
                  ),
                  child: const Icon(
                    Icons.emergency_outlined,
                    size: 60,
                    color: Color(0xFFDC3545),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 20),
            Text(
              tr(searching ? 'هیچ ئەنجامێک نەدۆزرایەوە' : 'هیچ ژمارەیەک نییە'),
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.w900,
                color: isDark ? Colors.white : const Color(0xFF1A1A2E),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              tr(searching
                  ? 'گەڕانەکەت هیچ ئەنجامێکی نەبوو'
                  : 'تکایە داتا لە داتابەیس زیاد بکە'),
              style: TextStyle(
                fontSize: 12,
                color: isDark ? Colors.white54 : Colors.grey.shade600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

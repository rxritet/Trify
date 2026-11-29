import 'package:flutter/material.dart';

import 'dart:async';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/widgets/travel_widgets.dart';
import '../planner_shell.dart';
import '../places_controller.dart';
import '../planner_state.dart';

class ExploreScreen extends StatefulWidget {
  const ExploreScreen({super.key, this.initialSavedOnly = false});
  final bool initialSavedOnly;
  @override
  State<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends State<ExploreScreen> {
  final searchController = TextEditingController();
  String query = '', category = 'Все';
  Timer? _debounce;
  late bool savedOnly = widget.initialSavedOnly;

  void _search(String value) {
    setState(() => query = value);
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 450), () {
      if (mounted) PlacesScope.of(context).search(value);
    });
  }

  @override
  void dispose() {
    _debounce?.cancel();
    searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final planner = PlannerScope.of(context);
    final controller = PlacesScope.of(context);
    return AnimatedBuilder(
      animation: controller,
      builder: (context, _) {
        final categories = [
          'Все',
          ...{
            for (final place in [...planner.customPlaces, ...controller.places])
              place.category,
          },
        ];
        final places = [...planner.customPlaces, ...controller.places]
            .where(
              (place) =>
                  (category == 'Все' || place.category == category) &&
                  (!savedOnly || planner.favorites.contains(place.id)) &&
                  (query.trim().isEmpty ||
                      '${place.name} ${place.region}'.toLowerCase().contains(
                        query.trim().toLowerCase(),
                      )),
            )
            .toList();
        return NotificationListener<ScrollNotification>(
          onNotification: (notification) {
            if (notification.depth == 0 &&
                notification.metrics.extentAfter < 350 &&
                controller.loadMoreError == null &&
                controller.status == PlacesLoadState.success) {
              controller.loadMore();
            }
            return false;
          },
          child: CustomScrollView(
            slivers: [
              SliverToBoxAdapter(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1120),
                    child: Padding(
                      padding: EdgeInsets.fromLTRB(
                        MediaQuery.sizeOf(context).width < 600 ? 22 : 40,
                        24,
                        MediaQuery.sizeOf(context).width < 600 ? 22 : 40,
                        0,
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Eyebrow(
                            'Следуй за любопытством',
                            color: context.colors.primary,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Места с характером',
                            style: Theme.of(context).textTheme.headlineLarge,
                          ),
                          const SizedBox(height: 12),
                          Text(
                            'Найди свою следующую точку на маршруте.',
                            style: TextStyle(color: context.colors.muted),
                          ),
                          const SizedBox(height: 24),
                          TextField(
                            controller: searchController,
                            onChanged: _search,
                            decoration: const InputDecoration(
                              hintText: 'Место или город',
                              prefixIcon: Icon(Icons.search),
                            ),
                          ),
                          const SizedBox(height: 18),
                          SingleChildScrollView(
                            scrollDirection: Axis.horizontal,
                            child: Row(
                              children: [
                                for (final item in categories)
                                  Padding(
                                    padding: const EdgeInsets.only(right: 8),
                                    child: ChoiceChip(
                                      label: Text(item),
                                      selected: category == item,
                                      showCheckmark: false,
                                      selectedColor: context.colors.accent,
                                      labelStyle: TextStyle(
                                        color: category == item
                                            ? context.colors.onAccent
                                            : context.colors.text,
                                      ),
                                      onSelected: (_) =>
                                          setState(() => category = item),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 12),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  controller.status == PlacesLoadState.loading
                                      ? 'Ищем места…'
                                      : 'Мест: ${places.length}',
                                  style: TextStyle(
                                    color: context.colors.muted,
                                    fontSize: 12,
                                  ),
                                ),
                              ),
                              FilterChip(
                                label: const Text('Избранное'),
                                labelStyle: TextStyle(
                                  color: savedOnly
                                      ? context.colors.onAccent
                                      : context.colors.text,
                                ),
                                avatar: Icon(
                                  Icons.bookmark_outline,
                                  size: 17,
                                  color: savedOnly
                                      ? context.colors.onAccent
                                      : context.colors.text,
                                ),
                                selected: savedOnly,
                                onSelected: (value) =>
                                    setState(() => savedOnly = value),
                              ),
                            ],
                          ),
                          const SizedBox(height: 20),
                          if (controller.status == PlacesLoadState.loading)
                            const Padding(
                              padding: EdgeInsets.only(top: 42),
                              child: Center(child: CircularProgressIndicator()),
                            )
                          else if (controller.status ==
                                  PlacesLoadState.failure &&
                              places.isEmpty)
                            EmptyMessage(
                              title: 'Не получилось загрузить места',
                              message:
                                  controller.errorMessage ??
                                  'Повторите попытку.',
                              icon: Icons.cloud_off_outlined,
                              action: TextButton(
                                onPressed: () => controller.search(query),
                                child: const Text('Повторить'),
                              ),
                            )
                          else if (places.isEmpty)
                            EmptyMessage(
                              title: savedOnly
                                  ? 'Пока ничего не сохранено'
                                  : 'Место не найдено',
                              message:
                                  'Попробуй другой запрос или сбрось фильтры.',
                              icon: Icons.search_off,
                              action: TextButton(
                                onPressed: () => setState(() {
                                  searchController.clear();
                                  query = '';
                                  category = 'Все';
                                  savedOnly = false;
                                  controller.search('');
                                }),
                                child: const Text('Сбросить фильтры'),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
              if (controller.status != PlacesLoadState.loading &&
                  controller.status != PlacesLoadState.failure &&
                  places.isNotEmpty)
                SliverLayoutBuilder(
                  builder: (context, constraints) {
                    final pageWidth = constraints.crossAxisExtent;
                    final margin = pageWidth < 600 ? 22.0 : 40.0;
                    final contentWidth =
                        (pageWidth > 1120 ? 1120.0 : pageWidth) - margin * 2;
                    final columns = contentWidth >= 820
                        ? 3
                        : contentWidth >= 520
                        ? 2
                        : 1;
                    final width = (contentWidth - (columns - 1) * 16) / columns;
                    final rows = (places.length / columns).ceil();
                    return SliverList.builder(
                      itemCount: rows,
                      itemBuilder: (context, row) => Center(
                        child: SizedBox(
                          width: contentWidth,
                          child: Padding(
                            padding: const EdgeInsets.only(bottom: 16),
                            child: Wrap(
                              spacing: 16,
                              children: [
                                for (
                                  var index = row * columns;
                                  index < (row + 1) * columns &&
                                      index < places.length;
                                  index++
                                )
                                  SizedBox(
                                    width: width,
                                    child: PlaceCard(
                                      place: places[index],
                                      onTap: () =>
                                          openPlace(context, places[index]),
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                ),
              SliverToBoxAdapter(
                child: Column(
                  children: [
                    if (controller.isLoadingMore)
                      const Center(
                        child: Padding(
                          padding: EdgeInsets.all(20),
                          child: CircularProgressIndicator(),
                        ),
                      )
                    else if (controller.nextOffset != null)
                      Center(
                        child: TextButton(
                          onPressed: controller.loadMore,
                          child: Text(
                            controller.loadMoreError == null
                                ? 'Показать ещё'
                                : 'Повторить загрузку',
                          ),
                        ),
                      ),
                    const SizedBox(height: 32),
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

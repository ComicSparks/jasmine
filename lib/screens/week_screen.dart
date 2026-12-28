import 'package:flutter/material.dart';
import 'package:jasmine/basic/commons.dart';
import 'package:jasmine/screens/components/comic_pager.dart';
import 'package:jasmine/screens/components/pager_capsule.dart';
import 'package:jasmine/screens/components/content_builder.dart';

import '../basic/methods.dart';

class WeekScreen extends StatefulWidget {
  const WeekScreen({super.key});

  @override
  State<WeekScreen> createState() => _WeekScreenState();
}

class _WeekScreenState extends State<WeekScreen> {
  late Future<WeekData> _weekData;
  late Key _key;

  @override
  void initState() {
    _weekData = methods.week(0);
    _key = UniqueKey();
    super.initState();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text("每周必看"),
      ),
      body: ContentBuilder<WeekData>(
          key: _key,
          future: _weekData,
          onRefresh: () async {
            _weekData = methods.week(0);
            _key = UniqueKey();
            setState(() {});
          },
          successBuilder: (context, data) {
            return _StandaloneWeekBody(data: data.requireData);
          }),
    );
  }
}

class _StandaloneWeekBody extends StatefulWidget {
  final WeekData data;

  const _StandaloneWeekBody({required this.data});

  @override
  State<_StandaloneWeekBody> createState() => _StandaloneWeekBodyState();
}

class _StandaloneWeekBodyState extends State<_StandaloneWeekBody> {
  late String _categoryId;
  late String _typeId;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.data.categories.isEmpty
        ? ""
        : widget.data.categories.first.id;
    _typeId = widget.data.types.isEmpty
        ? ""
        : widget.data.types.reversed.first.id;
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Row(
          children: [
            const Spacer(),
            DropdownButton<String>(
              underline: Container(),
              value: _categoryId,
              items: widget.data.categories
                  .map((e) => DropdownMenuItem(
                        value: e.id,
                        child: Text(e.time),
                      ))
                  .toList(),
              onChanged: (value) {
                setState(() {
                  _categoryId = value ?? _categoryId;
                });
              },
            ),
            const SizedBox(width: 12),
          ],
        ),
        Wrap(
          spacing: 8,
          children: [
            for (final t in widget.data.types.reversed)
              ChoiceChip(
                label: Text(t.displayTitle),
                selected: t.id == _typeId,
                onSelected: (_) {
                  setState(() {
                    _typeId = t.id;
                  });
                },
              ),
          ],
        ),
        Expanded(
          child: _categoryId.isEmpty || _typeId.isEmpty
              ? const Center(child: Text("每周必看暂无内容"))
              : WeekContent(
                  data: widget.data,
                  categoryId: _categoryId,
                  typeId: _typeId,
                  onPeriodChanged: (id) {
                    setState(() {
                      _categoryId = id;
                    });
                  },
                ),
        ),
      ],
    );
  }
}

class WeekContent extends StatefulWidget {
  final WeekData data;
  final String categoryId;
  final String typeId;
  final ValueChanged<String>? onPeriodChanged;

  const WeekContent({
    super.key,
    required this.data,
    required this.categoryId,
    required this.typeId,
    this.onPeriodChanged,
  });

  @override
  State<WeekContent> createState() => _WeekContentState();
}

class _WeekContentState extends State<WeekContent> {
  late String _categoryId;
  late String _typeId;

  @override
  void initState() {
    super.initState();
    _categoryId = widget.categoryId;
    _typeId = widget.typeId;
  }

  @override
  void didUpdateWidget(covariant WeekContent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.categoryId != widget.categoryId) {
      _categoryId = widget.categoryId;
    }
    if (oldWidget.typeId != widget.typeId) {
      _typeId = widget.typeId;
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_categoryId.isEmpty || _typeId.isEmpty) {
      return const Center(child: Text("每周必看暂无内容"));
    }
    return ComicPager(
      key: Key("WeekFilter_${_categoryId}_$_typeId"),
      onPage: (int page) async {
        if (_categoryId.isEmpty || _typeId.isEmpty) {
          throw StateError("每周必看缺少分类或期数");
        }
        final response = await methods.weekFilter(_categoryId, _typeId, page);
        return InnerComicPage(
          total: response.total,
          list: response.list,
        );
      },
      appendList: [
        _buildNextCard(),
      ],
    );
  }

  Widget _buildNextCard() {
    return GestureDetector(
      onTap: () {
        bool found = false;
        for (var category in widget.data.categories) {
          if (found) {
            setState(() {
              _categoryId = category.id;
            });
            widget.onPeriodChanged?.call(category.id);
            break;
          }
          if (category.id == _categoryId) {
            found = true;
          }
        }
        if (!found) {
          defaultToast(context, "没有更多了");
        }
      },
      child: const NextPageCapsule(text: '下一页'),
    );
  }
}

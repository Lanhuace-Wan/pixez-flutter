/*
 * Copyright (C) 2020. by perol_notsf, All rights reserved
 *
 * This program is free software: you can redistribute it and/or modify it under
 * the terms of the GNU General Public License as published by the Free Software
 * Foundation, either version 3 of the License, or (at your option) any later version.
 *
 *  This program is distributed in the hope that it will be useful, but WITHOUT ANY
 *  WARRANTY; without even the implied warranty of MERCHANTABILITY or FITNESS
 *  FOR A PARTICULAR PURPOSE.  See the GNU General Public License for more details.
 *
 *  You should have received a copy of the GNU General Public License along with
 *  this program. If not, see <http://www.gnu.org/licenses/>.
 */

import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/md3_common.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/sort_group.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/task_persist.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/theme/app_tokens.dart';

class JobPage extends StatefulWidget {
  const JobPage({super.key});

  @override
  State<JobPage> createState() => _JobPageState();
}

class _JobPageState extends State<JobPage> with SingleTickerProviderStateMixin {
  List<TaskPersist> _list = [];
  TaskPersistProvider taskPersistProvider = TaskPersistProvider();
  Timer? _timer;
  late AnimationController rotationController;
  final ScrollController _scrollController = ScrollController();
  bool _itemSimple = true;
  static const int statusAll = 10;

  @override
  void initState() {
    rotationController = AnimationController(
      duration: const Duration(milliseconds: 500),
      vsync: this,
    );
    _scrollController.addListener(() async {
      if (_scrollController.hasClients) {
        if (_scrollController.offset >=
            _scrollController.position.maxScrollExtent) {
          await _next();
        }
      }
    });
    super.initState();
    initMethod();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    rotationController.dispose();
    _timer?.cancel();
    super.dispose();
  }

  Future<void> initMethod() async {
    await taskPersistProvider.open();
    if (!mounted) return;
    _refresh();
    // initMethod also runs after every menu action; keep a single timer.
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (time) {
      _fetchLocal();
    });
  }

  Future<void> _fetchLocal() async {
    if (mounted) {
      setState(() {
        if (currentIndex == 1) {
          _list = fetcher.queue
              .where((element) => fetcher.urlPool.contains(element.url))
              .map(
                (e) => TaskPersist(
                  userName: e.illusts?.user.name ?? '',
                  title: e.illusts?.title ?? '',
                  url: e.url ?? '',
                  userId: e.illusts?.user.id ?? 0,
                  illustId: e.illusts?.id ?? 0,
                  fileName: e.fileName ?? '',
                  status: 1,
                ),
              )
              .toList();
        }
      });
    }
  }

  Future<void> _refresh() async {
    _page = 0;
    _endOfPage = false;
    final results = await taskPersistProvider.getDownloadTask(
      _page,
      toTaskStatus(currentIndex),
      asc,
    );
    if (mounted) {
      setState(() {
        _list = results;
      });
    }
  }

  Future<void> _reQueryFilter() async {
    final results = await taskPersistProvider.getDownloadTask(
      _page,
      toTaskStatus(currentIndex),
      asc,
    );
    if (mounted) {
      setState(() {
        _list = results;
      });
    }
  }

  bool _nextLoading = false;
  bool _endOfPage = false;

  Future<void> _next() async {
    if (_nextLoading || _endOfPage) return;
    _nextLoading = true;
    _page++;
    final results = await taskPersistProvider.getDownloadTask(
      _page,
      toTaskStatus(currentIndex),
      asc,
    );
    _endOfPage = results.length < 16;
    _nextLoading = false;
    if (mounted) {
      setState(() {
        _list += results;
      });
    }
  }

  int toTaskStatus(int index) {
    switch (index) {
      case 1:
        return 1;
      case 2:
        return 2;
      case 3:
        return 3;
      default:
        return statusAll;
    }
  }

  String toMessage(int i) {
    final l10n = I18n.of(context);
    switch (i) {
      case 0:
        return 'seed';
      case 1:
        return l10n.running;
      case 2:
        return l10n.complete;
      case 3:
        return l10n.failed;
      default:
        return 'seed';
    }
  }

  Widget _buildStatusBadge(BuildContext context, int status) {
    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);

    final (Color bg, Color fg, IconData icon) = switch (status) {
      1 => (
        colorScheme.primaryContainer,
        colorScheme.onPrimaryContainer,
        Icons.downloading_outlined,
      ),
      2 => (
        colorScheme.secondaryContainer,
        colorScheme.onSecondaryContainer,
        Icons.check_circle_outline,
      ),
      3 => (
        colorScheme.errorContainer,
        colorScheme.onErrorContainer,
        Icons.error_outline,
      ),
      _ => (
        colorScheme.surfaceContainerHighest,
        colorScheme.onSurfaceVariant,
        Icons.schedule,
      ),
    };

    return Container(
      padding: EdgeInsets.symmetric(
        horizontal: tokens.spacingSm,
        vertical: tokens.spacingXs,
      ),
      decoration: BoxDecoration(
        color: bg,
        borderRadius: BorderRadius.circular(tokens.radiusSm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(icon, size: 14, color: fg),
          SizedBox(width: tokens.spacingXs),
          Text(
            toMessage(status),
            style: theme.textTheme.labelSmall?.copyWith(
              color: fg,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  bool asc = false;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(I18n.of(context).task_progress),
        actions: [
          IconButton(
            onPressed: () {
              setState(() {
                _itemSimple = !_itemSimple;
              });
            },
            icon: Icon(
              _itemSimple ? Icons.hide_image_outlined : Icons.image_outlined,
            ),
          ),
          RotationTransition(
            turns: Tween(begin: 0.0, end: 0.5).animate(rotationController),
            child: IconButton(
              onPressed: () {
                if (asc) {
                  rotationController.forward();
                } else {
                  rotationController.reverse();
                }
                setState(() {
                  asc = !asc;
                });
                _reQueryFilter();
              },
              icon: const Icon(Icons.sort),
            ),
          ),
          buildIconButton(context),
        ],
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [_buildTopChip(), Expanded(child: _body())],
        ),
      ),
    );
  }

  IconButton buildIconButton(BuildContext context) {
    final l10n = I18n.of(context);
    return IconButton(
      icon: const Icon(Icons.more_vert),
      onPressed: () async {
        await showAppModalSheet<void>(
          context: context,
          builder: (sheetContext) {
            return SafeArea(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  ListTile(
                    leading: const Icon(Icons.refresh),
                    title: Text(l10n.retry_failed_tasks),
                    onTap: () async {
                      final results = await taskPersistProvider.getAllAccount();
                      for (final element in results) {
                        if (element.status == 3) {
                          _retryJob(element);
                        }
                      }
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.replay),
                    title: Text(l10n.retry_seed_task),
                    onTap: () async {
                      final results = await taskPersistProvider.getAllAccount();
                      for (final element in results) {
                        if (element.status == 0) {
                          _retryJob(element);
                        }
                      }
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                    },
                  ),
                  ListTile(
                    leading: const Icon(Icons.cleaning_services_outlined),
                    title: Text(l10n.clear_completed_tasks),
                    onTap: () async {
                      final results = await taskPersistProvider.getAllAccount();
                      for (final element in results) {
                        if (element.status == 2) {
                          _deleteJob(element);
                        }
                      }
                      if (sheetContext.mounted) {
                        Navigator.of(sheetContext).pop();
                      }
                    },
                  ),
                ],
              ),
            );
          },
        );
        initMethod();
      },
    );
  }

  int currentIndex = 0;
  int _page = 0;

  Widget _buildTopChip() {
    final l10n = I18n.of(context);
    final tokens = AppTokens.of(context);
    return Padding(
      padding: EdgeInsets.symmetric(
        horizontal: tokens.spacingLg,
        vertical: tokens.spacingSm,
      ),
      child: SizedBox(
        width: double.infinity,
        child: SortGroup(
          children: [l10n.all, l10n.running, l10n.complete, l10n.failed],
          onChange: (index) {
            if (_scrollController.hasClients) {
              _scrollController.jumpTo(0);
            }
            setState(() {
              currentIndex = index;
              if (currentIndex == 1) {
                _list = fetcher.queue
                    .where((element) => fetcher.urlPool.contains(element.url))
                    .map(
                      (e) => TaskPersist(
                        userName: e.illusts?.user.name ?? '',
                        title: e.illusts?.title ?? '',
                        url: e.url ?? '',
                        userId: e.illusts?.user.id ?? 0,
                        illustId: e.illusts?.id ?? 0,
                        fileName: e.fileName ?? '',
                        status: 1,
                      ),
                    )
                    .toList();
              } else {
                _refresh();
              }
            });
          },
        ),
      ),
    );
  }

  Widget _body() {
    final trueList = asc ? _list.reversed.toList() : _list;
    if (trueList.isEmpty) {
      return AppEmptyState(
        icon: Icons.download_done_outlined,
        title: I18n.of(context).task_progress,
        subtitle: I18n.of(context).no_more_data,
      );
    }
    return ListView.builder(
      controller: _scrollController,
      padding: const EdgeInsets.only(bottom: 16),
      itemBuilder: (context, index) => _buildItem(trueList[index], index),
      itemCount: trueList.length,
    );
  }

  double? _progressValue(JobEntity jobEntity) {
    final maxVal = jobEntity.max ?? 0;
    final minVal = jobEntity.min ?? 0;
    if (maxVal <= 0) return null;
    return (minVal / maxVal).clamp(0.0, 1.0);
  }

  Widget _buildItem(TaskPersist taskPersist, int index) {
    final JobEntity? jobEntity = fetcher.jobMaps[taskPersist.url];
    final effectiveStatus = jobEntity?.status ?? taskPersist.status;
    if (currentIndex != 0 && effectiveStatus != currentIndex) {
      return const SizedBox.shrink();
    }

    final theme = Theme.of(context);
    final colorScheme = theme.colorScheme;
    final tokens = AppTokens.of(context);
    final showProgress = jobEntity != null && jobEntity.status != 2;

    return Card(
      margin: EdgeInsets.symmetric(
        horizontal: tokens.spacingLg,
        vertical: tokens.spacingXs + 2,
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: () {
          Leader.push(context, IllustLightingPage(id: taskPersist.illustId));
        },
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                if (!_itemSimple)
                  SizedBox(
                    width: 88,
                    height: 88,
                    child: PixivImage(
                      taskPersist.medium ?? taskPersist.url,
                      fit: BoxFit.cover,
                      height: 88,
                      width: 88,
                    ),
                  ),
                Expanded(
                  child: Padding(
                    padding: EdgeInsets.all(tokens.spacingMd),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                taskPersist.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.titleSmall,
                              ),
                            ),
                            SizedBox(width: tokens.spacingSm),
                            _buildStatusBadge(context, effectiveStatus),
                          ],
                        ),
                        SizedBox(height: tokens.spacingXs),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                taskPersist.userName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall?.copyWith(
                                  color: colorScheme.primary,
                                ),
                              ),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.refresh, size: 20),
                              onPressed: () => _retryJob(taskPersist),
                            ),
                            IconButton(
                              visualDensity: VisualDensity.compact,
                              icon: const Icon(Icons.delete_outline, size: 20),
                              onPressed: () => _deleteJob(taskPersist),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ],
            ),
            if (showProgress)
              LinearProgressIndicator(
                value: _progressValue(jobEntity),
                backgroundColor: colorScheme.surfaceContainerHighest,
              ),
          ],
        ),
      ),
    );
  }

  Future<void> _deleteJob(TaskPersist persist) async {
    await taskPersistProvider.remove(persist.id!);
    fetcher.jobMaps.remove(persist.url);
    fetcher.queue.removeWhere((element) => element.url == persist.url);
    if (mounted) {
      setState(() {
        _list.removeWhere((element) => element.id == persist.id);
      });
    }
  }

  Future<void> _retryJob(TaskPersist persist) async {
    if (persist.status == 2) return;
    await _deleteJob(persist);
    final taskPersist = persist;
    await taskPersistProvider.insert(taskPersist);
    await fetcher.save(persist.url, taskPersist.toIllusts(), persist.fileName);
    _refresh();
  }
}

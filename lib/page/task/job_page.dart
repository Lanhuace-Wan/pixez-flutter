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

import 'package:material_ui/material_ui.dart';
import 'package:pixez/component/app_state_view.dart';
import 'package:pixez/component/md3_confirmation_dialog.dart';
import 'package:pixez/component/md3_progress.dart';
import 'package:pixez/component/pixez_icon_button.dart';
import 'package:pixez/component/pixiv_image.dart';
import 'package:pixez/component/sort_group.dart';
import 'package:pixez/er/fetcher.dart';
import 'package:pixez/er/leader.dart';
import 'package:pixez/i18n.dart';
import 'package:pixez/main.dart';
import 'package:pixez/models/task_persist.dart';
import 'package:pixez/page/picture/illust_lighting_page.dart';
import 'package:pixez/store/save_store.dart';
import 'package:pixez/utils/motion_util.dart';
import 'package:pixez/utils/window_size_class.dart';

class JobPage extends StatefulWidget {
  final TaskPersistProvider? taskPersistProvider;

  const JobPage({super.key, this.taskPersistProvider});

  @override
  _JobPageState createState() => _JobPageState();
}

class _JobPageState extends State<JobPage> with SingleTickerProviderStateMixin {
  List<TaskPersist> _list = [];
  late TaskPersistProvider taskPersistProvider;
  bool _isListeningToFetcher = false;
  late AnimationController rotationController;
  ScrollController _scrollController = ScrollController();
  bool _itemSimple = true;
  bool _autoRefreshPaused = false;
  int STATUS_ALL = 10;

  @override
  void initState() {
    taskPersistProvider = widget.taskPersistProvider ?? TaskPersistProvider();
    rotationController = AnimationController(
        duration: const Duration(milliseconds: 500), vsync: this);
    _scrollController.addListener(() async {
      if (_scrollController.hasClients) {
        if (_scrollController.offset >=
            _scrollController.position.maxScrollExtent) {
          await _next();
        }
      }
    });
    super.initState();
    _attachFetcherListener();
    initMethod();
  }

  @override
  void dispose() {
    _detachFetcherListener();
    _scrollController.dispose();
    rotationController.dispose();
    super.dispose();
  }

  initMethod() async {
    await taskPersistProvider.open();
    if (!mounted) return;
    _refresh();
  }

  void _attachFetcherListener() {
    if (_isListeningToFetcher) return;
    fetcher.addListener(_onFetcherChanged);
    _isListeningToFetcher = true;
  }

  void _detachFetcherListener() {
    if (!_isListeningToFetcher) return;
    fetcher.removeListener(_onFetcherChanged);
    _isListeningToFetcher = false;
  }

  void _onFetcherChanged() {
    if (!mounted || _autoRefreshPaused) return;
    final isProgress = fetcher.lastChangeType == FetcherChangeType.progress;
    if (isProgress && (currentIndex == 2 || currentIndex == 3)) {
      return;
    }
    _fetchLocal();
  }

  void _toggleAutoRefresh() {
    setState(() {
      _autoRefreshPaused = !_autoRefreshPaused;
    });
    if (_autoRefreshPaused) {
      _detachFetcherListener();
    } else {
      _attachFetcherListener();
      _fetchLocal();
    }
  }

  void _manualRefresh() {
    _fetchLocal();
    if (currentIndex != 1) {
      _refresh();
    }
  }

  List<TaskPersist> _buildRunningList() {
    final items = fetcher.queue
        .where((element) => fetcher.urlPool.contains(element.url))
        .map((e) => TaskPersist(
            userName: e.illusts?.user.name ?? "",
            title: e.illusts?.title ?? "",
            url: e.url ?? "",
            userId: e.illusts?.user.id ?? 0,
            illustId: e.illusts?.id ?? 0,
            fileName: e.fileName ?? "",
            status: 1))
        .toList();
    return asc ? items.reversed.toList() : items;
  }

  _fetchLocal() async {
    if (mounted) {
      setState(() {
        if (currentIndex == 1) {
          _list = _buildRunningList();
        }
      });
    }
  }

  _refresh() async {
    _page = 0;
    _endOfPage = false;
    final results = await taskPersistProvider.getDownloadTask(
        _page, toTaskStatus(currentIndex), asc);
    if (mounted) {
      setState(() {
        _list = results;
      });
    }
  }

  _reQueryFilter() async {
    _page = 0;
    _endOfPage = false;
    if (_scrollController.hasClients) {
      _scrollController.jumpTo(0);
    }
    if (currentIndex == 1) {
      if (mounted) {
        setState(() {
          _list = _buildRunningList();
        });
      }
      return;
    }
    final results = await taskPersistProvider.getDownloadTask(
        _page, toTaskStatus(currentIndex), asc);
    if (mounted) {
      setState(() {
        _list = results;
      });
    }
  }

  bool _nextLoading = false;
  bool _endOfPage = false;

  _next() async {
    if (_nextLoading || _endOfPage) return;
    _nextLoading = true;
    _page++;
    final results = await taskPersistProvider.getDownloadTask(
        _page, toTaskStatus(currentIndex), asc);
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
        return STATUS_ALL;
    }
  }

  String toMessage(int i) {
    switch (i) {
      case 0:
        return I18n.of(context).enqueued;
      case 1:
        return I18n.of(context).running;
      case 2:
        return I18n.of(context).complete;
      case 3:
        return I18n.of(context).failed;
      default:
        return I18n.of(context).enqueued;
    }
  }

  Widget _buildStatusWidget(int i) {
    switch (i) {
      case 0:
        return Text(I18n.of(context).enqueued,
            style: Theme.of(context).textTheme.bodySmall);
      case 1:
        return Text(I18n.of(context).running,
            style: Theme.of(context).textTheme.bodySmall);
      case 2:
        return Icon(
          Icons.check_circle,
          color: Theme.of(context).colorScheme.primary,
          size: 16,
        );
      case 3:
        return Icon(
          Icons.error,
          color: Theme.of(context).colorScheme.error,
          size: 16,
        );
      default:
        return Text(
          I18n.of(context).enqueued,
          style: Theme.of(context).textTheme.bodySmall,
        );
    }
  }

  bool asc = false;

  void _showFeedbackSnackBar(String message) {
    if (!mounted) return;
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message)));
  }

  void _toggleThumbnails() {
    setState(() {
      _itemSimple = !_itemSimple;
    });
  }

  @override
  Widget build(BuildContext context) {
    final isCompact =
        WindowSizeClass.fromWidth(MediaQuery.sizeOf(context).width).isCompact;
    return Scaffold(
      appBar: AppBar(
        title: Text(I18n.of(context).task_progress),
        actions: [
          MergeSemantics(
            child: PixEzIconButton(
              semanticLabel: _autoRefreshPaused
                  ? I18n.of(context).resume_auto_refresh
                  : I18n.of(context).pause_auto_refresh,
              toggled: _autoRefreshPaused,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: _toggleAutoRefresh,
              icon: Icon(
                _autoRefreshPaused ? Icons.play_arrow : Icons.pause,
              ),
            ),
          ),
          if (!isCompact) ...[
            PixEzIconButton(
              semanticLabel: I18n.of(context).manual_refresh,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: _manualRefresh,
              icon: const Icon(Icons.refresh),
            ),
            PixEzIconButton(
              semanticLabel: _itemSimple
                  ? I18n.of(context).show
                  : I18n.of(context).hide,
              toggled: _itemSimple,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: _toggleThumbnails,
              icon: _itemSimple
                  ? const Icon(Icons.hide_image)
                  : const Icon(Icons.image),
            ),
          ],
          RotationTransition(
            turns: Tween(begin: 0.0, end: 0.5).animate(rotationController),
            child: PixEzIconButton(
              semanticLabel: I18n.of(context).sort_order,
              toggled: asc,
              constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
              onPressed: () {
                final duration = MotionUtil.resolveDuration(
                  context,
                  const Duration(milliseconds: 500),
                );
                rotationController.duration = duration;
                if (duration == Duration.zero) {
                  rotationController.value = asc ? 1.0 : 0.0;
                } else if (asc) {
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
          buildIconButton(context, isCompact: isCompact),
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

  Widget buildIconButton(BuildContext context, {bool isCompact = false}) {
    return PixEzIconButton(
        semanticLabel: I18n.of(context).more,
        constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
        icon: const Icon(Icons.more_vert),
        onPressed: () async {
          final action = await showModalBottomSheet<String>(
              context: context,
              useSafeArea: true,
              showDragHandle: true,
              builder: (sheetContext) {
                return SafeArea(
                  top: false,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Padding(
                        padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                        child: Text(
                          I18n.of(context).task_progress,
                          style: Theme.of(sheetContext).textTheme.titleMedium,
                        ),
                      ),
                      const Divider(height: 1),
                      if (isCompact) ...[
                        ListTile(
                          leading: const Icon(Icons.refresh),
                          title: Text(I18n.of(context).manual_refresh),
                          onTap: () {
                            Navigator.of(sheetContext).pop('manual_refresh');
                          },
                        ),
                        ListTile(
                          leading: Icon(
                            _itemSimple ? Icons.image : Icons.hide_image,
                          ),
                          title: Text(
                            _itemSimple
                                ? I18n.of(context).show
                                : I18n.of(context).hide,
                          ),
                          onTap: () {
                            Navigator.of(sheetContext).pop('toggle_thumbnails');
                          },
                        ),
                      ],
                      ListTile(
                        leading: const Icon(Icons.refresh_rounded),
                        title: Text(I18n.of(context).retry_failed_tasks),
                        onTap: () {
                          Navigator.of(sheetContext).pop('retry_failed');
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.replay_rounded),
                        title: Text(I18n.of(context).retry_seed_task),
                        onTap: () {
                          Navigator.of(sheetContext).pop('retry_seed');
                        },
                      ),
                      ListTile(
                        leading: const Icon(Icons.delete_sweep_outlined),
                        title: Text(I18n.of(context).clear_completed_tasks),
                        onTap: () {
                          Navigator.of(sheetContext).pop('clear_completed');
                        },
                      )
                    ],
                  ),
                );
              });
          if (action == 'manual_refresh' && mounted) {
            _manualRefresh();
          } else if (action == 'toggle_thumbnails' && mounted) {
            _toggleThumbnails();
          } else if (action == 'retry_failed' && mounted) {
            final count = await _retryTasksByStatus(3);
            if (mounted) {
              await _refresh();
              _showFeedbackSnackBar(
                count > 0
                    ? '${I18n.of(context).retry_failed_tasks} ($count)'
                    : I18n.of(context).state_empty_title,
              );
            }
          } else if (action == 'retry_seed' && mounted) {
            final count = await _retryTasksByStatus(0);
            if (mounted) {
              await _refresh();
              _showFeedbackSnackBar(
                count > 0
                    ? '${I18n.of(context).retry_seed_task} ($count)'
                    : I18n.of(context).state_empty_title,
              );
            }
          } else if (action == 'clear_completed' && mounted) {
            final confirmed = await showMd3DestructiveConfirmDialog(
              context: context,
              title: I18n.of(context).clear_completed_tasks,
              confirmLabel: I18n.of(context).clear,
            );
            if (confirmed) {
              final count = await _clearCompletedTasks();
              if (mounted) {
                await _refresh();
                _showFeedbackSnackBar(
                  count > 0
                      ? '${I18n.of(context).clear_completed_tasks} ($count)'
                      : I18n.of(context).state_empty_title,
                );
              }
            }
          }
        });
  }

  int currentIndex = 0;
  int _page = 0;

  Widget _buildTopChip() {
    return Padding(
      padding: const EdgeInsets.only(left: 16.0),
      child: SortGroup(
        children: [
          I18n.of(context).all,
          I18n.of(context).running,
          I18n.of(context).complete,
          I18n.of(context).failed,
        ],
        onChange: (index) {
          if (_scrollController.hasClients) {
            _scrollController.jumpTo(0);
          }
          setState(() {
            this.currentIndex = index;
            if (currentIndex == 1) {
              _list = _buildRunningList();
            } else {
              _refresh();
            }
          });
        },
      ),
    );
  }

  Widget _body() {
    final visibleList = currentIndex == 0
        ? _list
        : _list.where((taskPersist) {
            final jobEntity = fetcher.jobMaps[taskPersist.url];
            return (jobEntity?.status ?? taskPersist.status) == currentIndex;
          }).toList();
    if (visibleList.isEmpty) {
      final l10n = I18n.of(context);
      return AppEmptyView(
        icon: Icons.download_done_outlined,
        title: l10n.state_empty_title,
        message: l10n.state_empty_message,
        actionLabel: l10n.refresh,
        actionIcon: Icons.refresh_rounded,
        useTonalAction: true,
        onAction: _manualRefresh,
      );
    }
    return ListView.builder(
      controller: _scrollController,
      itemBuilder: (context, index) {
        final item = visibleList[index];
        return _buildItem(item, index);
      },
      itemCount: visibleList.length,
    );
  }

  Widget _buildItem(TaskPersist taskPersist, int index) {
    JobEntity? jobEntity = fetcher.jobMaps[taskPersist.url];
    return Card(
      margin: EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.all(Radius.circular(12))),
      child: InkWell(
        onTap: () {
          Leader.push(context, IllustLightingPage(id: taskPersist.illustId));
        },
        child: Stack(
          children: [
            Row(
              children: [
                (!_itemSimple)
                    ? Container(
                        child: Stack(
                          children: [
                            Container(
                              height: 100,
                              width: 100,
                              child: PixivImage(
                                taskPersist.medium ?? taskPersist.url,
                                fit: BoxFit.cover,
                                height: 100,
                                width: 100,
                              ),
                            ),
                            (jobEntity != null && jobEntity.status != 2)
                                ? Container(
                                    height: 100,
                                    width: 100,
                                    child: Center(
                                      child: CircularProgressIndicator(
                                        value: safeDownloadProgress(
                                          jobEntity.min,
                                          jobEntity.max,
                                        ),
                                        backgroundColor: Theme.of(context)
                                            .colorScheme
                                            .surfaceContainerHighest,
                                      ),
                                    ),
                                  )
                                : Container(
                                    height: 100,
                                    width: 100,
                                  ),
                          ],
                        ),
                        width: 100,
                        height: 100,
                      )
                    : Container(
                        width: 8,
                      ),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Padding(
                              padding: const EdgeInsets.all(8.0),
                              child: Text(
                                taskPersist.title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: Theme.of(context).textTheme.bodyLarge,
                              ),
                            ),
                          ),
                          if (_itemSimple) ...[
                            PixEzIconButton(
                              semanticLabel: I18n.of(context).retry,
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              onPressed: () {
                                _retryJob(taskPersist);
                              },
                              icon: const Icon(Icons.refresh),
                            ),
                            PixEzIconButton(
                              semanticLabel: I18n.of(context).delete,
                              constraints: const BoxConstraints(
                                minWidth: 48,
                                minHeight: 48,
                              ),
                              onPressed: () {
                                _confirmDeleteJob(taskPersist);
                              },
                              icon: const Icon(Icons.delete),
                            ),
                          ],
                          Padding(
                            padding: const EdgeInsets.only(right: 16.0),
                            child: _buildStatusWidget(
                                jobEntity?.status ?? taskPersist.status),
                          ),
                        ],
                      ),
                      Padding(
                        padding:
                            const EdgeInsets.symmetric(horizontal: 8.0),
                        child: Text(
                          taskPersist.userName,
                          style: Theme.of(context).textTheme.bodySmall?.copyWith(
                                color: Theme.of(context).colorScheme.primary,
                              ),
                        ),
                      ),
                      (!_itemSimple)
                          ? Row(
                              mainAxisAlignment:
                                  MainAxisAlignment.spaceBetween,
                              mainAxisSize: MainAxisSize.max,
                              crossAxisAlignment: CrossAxisAlignment.center,
                              children: [
                                Text(" "),
                                Row(
                                  children: [
                                    PixEzIconButton(
                                      semanticLabel: I18n.of(context).retry,
                                      constraints: const BoxConstraints(
                                        minWidth: 48,
                                        minHeight: 48,
                                      ),
                                      onPressed: () {
                                        _retryJob(taskPersist);
                                      },
                                      icon: const Icon(Icons.refresh),
                                    ),
                                    PixEzIconButton(
                                      semanticLabel: I18n.of(context).delete,
                                      constraints: const BoxConstraints(
                                        minWidth: 48,
                                        minHeight: 48,
                                      ),
                                      onPressed: () {
                                        _confirmDeleteJob(taskPersist);
                                      },
                                      icon: const Icon(Icons.delete),
                                    ),
                                  ],
                                )
                              ],
                            )
                          : Container(
                              height: 10,
                            ),
                    ],
                  ),
                ),
              ],
            ),
            (jobEntity != null && jobEntity.status != 2)
                ? Positioned(
                    left: 0.0,
                    right: 0.0,
                    bottom: 0.0,
                    child: LinearProgressIndicator(
                      value: safeDownloadProgress(
                        jobEntity.min,
                        jobEntity.max,
                      ),
                      backgroundColor: Theme.of(context)
                          .colorScheme
                          .surfaceContainerHighest,
                    ),
                  )
                : Container(),
          ],
        ),
      ),
    );
  }

  Future<void> _confirmDeleteJob(TaskPersist persist) async {
    final confirmed = await showMd3DestructiveConfirmDialog(
      context: context,
      title: "${I18n.of(context).delete}?",
      content: persist.title.isNotEmpty ? persist.title : null,
      confirmLabel: I18n.of(context).delete,
    );
    if (confirmed) {
      await _deleteJob(persist);
    }
  }

  Future _deleteJob(TaskPersist persist) async {
    if (persist.id != null) {
      await taskPersistProvider.remove(persist.id!);
    }
    fetcher.removeJob(persist.url);
    if (mounted) {
      setState(() {
        _list.removeWhere((element) => persist.id != null
            ? element.id == persist.id
            : element.url == persist.url);
      });
    }
  }

  Future<int> _retryTasksByStatus(int status) async {
    if (status == 2) return 0;
    final tasks = await taskPersistProvider.getTasksByStatus(status);
    if (tasks.isEmpty) return 0;
    final urls = tasks.map((e) => e.url).toSet();
    fetcher.removeJobs(urls);
    await taskPersistProvider.replaceBatch(tasks);
    for (final task in tasks) {
      await fetcher.save(task.url, task.toIllusts(), task.fileName);
    }
    return tasks.length;
  }

  Future<int> _clearCompletedTasks() async {
    final tasks = await taskPersistProvider.getTasksByStatus(2);
    if (tasks.isEmpty) return 0;
    await taskPersistProvider.deleteByStatus(2);
    final urls = tasks.map((e) => e.url).toSet();
    fetcher.removeJobs(urls);
    return tasks.length;
  }

  Future _retryJob(TaskPersist persist) async {
    if (persist.status == 2) return;
    await _deleteJob(persist);
    final taskPersist = persist;
    await taskPersistProvider.insert(taskPersist);
    await fetcher.save(persist.url, taskPersist.toIllusts(), persist.fileName);
    await _refresh();
    if (mounted) {
      _showFeedbackSnackBar(
        persist.title.isNotEmpty
            ? '${I18n.of(context).retry}: ${persist.title}'
            : I18n.of(context).retry,
      );
    }
  }
}

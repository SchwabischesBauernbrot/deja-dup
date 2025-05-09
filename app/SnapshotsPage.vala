/* -*- Mode: Vala; indent-tabs-mode: nil; tab-width: 2 -*-
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText: Michael Terry
 */

using GLib;

[GtkTemplate (ui = "/org/gnome/DejaDup/SnapshotsPage.ui")]
public class SnapshotsPage : Adw.NavigationPage
{
  public signal void browse(DejaDup.Operation.State state, string tag);

  public void scan(DejaDup.Backend? backend = null)
  {
    saved_state = null;

    try {
      var op = OperationLauncher.get_instance().create_list_snapshots(backend);
      operation.set(op);

      op.collection_dates.connect(handle_collection_dates);
      status_page.connect_to_operation(op);

      op.start.begin();
    } catch (Error e) {
      status_page.set_error_state(e.message);
    }

    stack.visible_child_name = "operation";
  }

  [GtkChild]
  unowned Gtk.Stack stack;
  [GtkChild]
  unowned Gtk.ListBox list_view;
  [GtkChild]
  unowned OperationStatusPage status_page;

  WeakRef operation;
  DejaDup.Operation.State saved_state;

  construct {
    var op_watcher = DejaDup.OperationWatcher.get_instance();
    op_watcher.bind_property(
      "active", list_view, "sensitive",
      BindingFlags.SYNC_CREATE | BindingFlags.INVERT_BOOLEAN
    );
  }

  [GtkCallback]
  void handle_hiding()
  {
    var op = operation.get() as DejaDup.Operation;
    if (op != null)
      op.stop();
    operation.set(null);
  }

  void handle_collection_dates(DejaDup.Operation op, List<DejaDup.SnapshotInfo> dates)
  {
    saved_state = op.get_state();

    if (dates.length() == 0) {
      stack.visible_child_name = "no-snapshots";
      return;
    }

    dates.sort((a, b) => {return a.time.compare(b.time);});

    list_view.remove_all();
    dates.foreach((info) => {
      info.time = info.time.to_local();

      var user_str = info.time.format("%c");
      list_view.prepend(make_row(user_str, info.external_description, info.tag));
    });

    stack.visible_child_name = "list";
  }

  Gtk.Widget make_row(string title, string? desc, string tag)
  {
    var row = new Adw.ActionRow();
    row.activatable = true;
    row.title = title;
    row.subtitle = desc;
    row.add_suffix(new Gtk.Image.from_icon_name("go-next-symbolic"));
    row.set_data_full("tag", tag.dup(), free);
    return row;
  }

  [GtkCallback]
  void row_activated(Gtk.ListBoxRow row)
  {
    var tag = row.get_data<string>("tag");
    browse(saved_state, tag);
  }
}

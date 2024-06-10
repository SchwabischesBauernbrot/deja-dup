/* -*- Mode: Vala; indent-tabs-mode: nil; tab-width: 2 -*-
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText: Michael Terry
 */

using GLib;

[GtkTemplate (ui = "/org/gnome/DejaDup/TimeCombo.ui")]
public class TimeCombo : Adw.Bin
{
  public string when { get; private set; default = null; }

  public void register_operation(DejaDup.OperationStatus op)
  {
    clear();
    op.collection_dates.connect(fill_combo_with_dates);
  }

  public string get_active_text()
  {
    var item = (Item)combo.selected_item;
    return item == null ? null : item.label;
  }

  public void clear()
  {
    store.remove_all();
    when = null;
    box.visible = false;
  }

  [GtkChild]
  unowned Gtk.Box box;
  [GtkChild]
  unowned Gtk.DropDown combo;

  ListStore store;
  construct
  {
    store = new ListStore(typeof(Item));
    combo.model = store;
    combo.notify["selected-item"].connect(update_when);
  }

  public class Item : Object {
    public string label {get; internal set;}
    public string tag {get; construct;}

    public Item(string label, string tag) {
      Object(label: label, tag: tag);
    }
  }

  void update_when() {
    var item = (Item)combo.selected_item;
    when = item == null ? null : item.tag;
  }

  static bool is_same_day(DateTime one, DateTime two)
  {
    return one.get_year() == two.get_year() &&
           one.get_day_of_year() == two.get_day_of_year();
  }

  string label_for_info(string time, DejaDup.SnapshotInfo info)
  {
    if (info.description != null && info.description != "") {
      return time + " (" + info.description + ")";
    }
    return time;
  }

  void fill_combo_with_dates(DejaDup.OperationStatus op, List<DejaDup.SnapshotInfo> dates)
  {
    clear();
    if (dates.length() == 0)
      return;

    dates.sort((a, b) => {return a.time.compare(b.time);});

    DateTime prev_datetime = null;
    dates.foreach((info) => {
      var datetime = info.time.to_local();

      var format = "%x";
      if (prev_datetime != null && is_same_day(prev_datetime, datetime)) {
        // Translators: %x is the current date, %X is the current time.
        // This will be in a list with other strings that just have %x (the
        // current date).  So make sure if you change this, it still makes
        // sense in that context.
        format = _("%x %X");

        // Replace previous item's label too (in case it was the first on this day)
        ((Item)store.get_item(0)).label = label_for_info(prev_datetime.format(format), info);
      }

      prev_datetime = datetime;
      var user_str = label_for_info(datetime.format(format), info);
      store.insert(0, new Item(user_str, info.tag));
    });

    combo.selected = 0;
    box.visible = true;
  }
}

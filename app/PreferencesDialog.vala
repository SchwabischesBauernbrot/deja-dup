/* -*- Mode: Vala; indent-tabs-mode: nil; tab-width: 2 -*-
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText: Michael Terry
 */

using GLib;

[GtkTemplate (ui = "/org/gnome/DejaDup/PreferencesDialog.ui")]
public class PreferencesDialog : Adw.PreferencesDialog
{
  ~PreferencesDialog()
  {
    debug("Finalizing PreferencesDialog\n");
  }
}

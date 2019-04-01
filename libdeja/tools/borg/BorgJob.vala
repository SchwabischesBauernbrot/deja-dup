/* -*- Mode: Vala; indent-tabs-mode: nil; tab-width: 2 -*- */
/*
    This file is part of Déjà Dup.
    For copyright information, see AUTHORS.

    Déjà Dup is free software: you can redistribute it and/or modify
    it under the terms of the GNU General Public License as published by
    the Free Software Foundation, either version 3 of the License, or
    (at your option) any later version.

    Déjà Dup is distributed in the hope that it will be useful,
    but WITHOUT ANY WARRANTY; without even the implied warranty of
    MERCHANTABILITY or FITNESS FOR A PARTICULAR PURPOSE.  See the
    GNU General Public License for more details.

    You should have received a copy of the GNU General Public License
    along with Déjà Dup.  If not, see <http://www.gnu.org/licenses/>.
*/

using GLib;

internal class BorgJob : DejaDup.ToolJob
{
  public override async void start()
  {
    prepare();
    yield start_inst_for_mode();
  }

  public override void cancel() {
    cancel_inst();
  }
  public override void stop() {}
  public override void pause(string? reason) {}
  public override void resume() {}

  enum BorgMode {
    INIT = DejaDup.ToolJob.Mode.LAST_MODE + 1,
  }

  BorgInstance inst;
  bool restart_when_done = false;
  int active_mode = DejaDup.ToolJob.Mode.INVALID;

  void prepare()
  {
    // Do any initial setup that a given mode requires
    active_mode = mode;

    switch (active_mode) {
    case DejaDup.ToolJob.Mode.BACKUP:
      assert(tag == null);
      var now = new DateTime.now_utc();
      tag = "%s.%s".printf(Config.PACKAGE, now.format("%s"));
      break;

    case DejaDup.ToolJob.Mode.RESTORE:
      // borg always writes to the current directory
      Environment.set_current_dir(local.get_path());
      break;
    }
  }

  string get_remote(bool add_tag = true)
  {
    bool needs_root = false; // FIXME
    var repo = backend.get_location(true, ref needs_root);
    if (add_tag && tag != null)
      repo += "::" + tag;
    return repo;
  }

  void handle_done(BorgInstance? _inst, bool success, bool cancelled)
  {
    if (success && restart_when_done) {
      active_mode = mode;
      restart_when_done = false;
      start_inst_for_mode.begin();
    }
    else {
      disconnect_inst();
      done(success, cancelled, null);
    }
  }

  void cancel_inst()
  {
    disconnect_inst();
    done(false, true, null);
  }

  // This will treat a < b iff a is 'lower' in the file tree than b
  int cmp_prefix(File? a, File? b)
  {
    if (a == null && b == null)
      return 0;
    else if (b == null || a.has_prefix(b))
      return -1;
    else if (a == null || b.has_prefix(a))
      return 1;
    else
      return 0;
  }

  void add_include_excludes(ref List<string> argv)
  {
    argv.append("--pattern=Psh");

    // TODO: Figure out a more reasonable way to order regexps and files.
    // For now, just stick regexps in the beginning, as they are more general.
    foreach (string r in exclude_regexps) {
      argv.append("--pattern=-" + r);
    }

    // We need to make sure that the most specific includes/excludes will
    // be first in the list (duplicity uses only first matched dir).  Includes
    // will be preferred if the same dir is present in both lists.
    includes.sort((CompareFunc)cmp_prefix);
    excludes.sort((CompareFunc)cmp_prefix);

    argv.append("--pattern=Ppp");

    foreach (File i in includes) {
      var excludes2 = excludes.copy();
      foreach (File e in excludes2) {
        if (e.has_prefix(i)) {
          argv.append("--pattern=-" + e.get_path());
          excludes.remove(e);
        }
      }
      argv.append("--pattern=R" + i.get_path());
      argv.append("--pattern=+" + i.get_path());
    }
    foreach (File e in excludes) {
      argv.append("--pattern=-" + e.get_path());
    }
  }

  // Returns null if not a log message.
  // Returns "" if no msgid defined.
  string? get_log_msgid(Json.Reader reader)
  {
    reader.read_member("type");
    var type = reader.get_string_value();
    reader.end_member();

    if (type != "log_message")
      return null;

    var msgid = "";
    if (reader.read_member("msgid"))
      msgid = reader.get_string_value();
    reader.end_member();

    return msgid;
  }

  // Returns true if processing should stop
  bool process_common_log_messages(Json.Reader reader)
  {
    var msgid = get_log_msgid(reader);
    if (msgid == null)
      return false;

    reader.read_member("levelname");
    var levelname = reader.get_string_value();
    reader.end_member();

    if (msgid == "" && levelname == "ERROR") {
      reader.read_member("message");
      var message = reader.get_string_value();
      reader.end_member();
      raise_error(_("Failed with an unknown error."), message);
      return true;
    }

    if (msgid == "PassphraseWrong") {
      bad_encryption_password();
      return true;
    }

    return false;
  }

  void process_progress(Json.Reader reader)
  {
    reader.read_member("current");
    var current = reader.get_int_value();
    reader.end_member();

    reader.read_member("total");
    var total = reader.get_int_value();
    reader.end_member();

    if (total > 0) {
      progress(((double)current) / total);
    }
  }

  void process_list_item(Json.Reader reader)
  {
    reader.read_member("mtime");
    var mtime = reader.get_string_value();
    reader.end_member();

    reader.read_member("path");
    var path = reader.get_string_value();
    reader.end_member();

    listed_current_files(mtime, path);
  }

  void process_status(Json.Reader reader)
  {
    var dates = new Tree<DateTime, string>(DejaDup.date_time_reverse_compare);

    reader.read_member("archives");
    for (int i = 0; i < reader.count_elements(); i++) {
      reader.read_element(i);

      reader.read_member("archive");
      var tag = reader.get_string_value();
      reader.end_member();

      reader.read_member("time");
      var strtime = reader.get_string_value();
      reader.end_member();

      var time = new DateTime.from_iso8601(strtime, new TimeZone.utc());
      dates.insert(time, tag);

      reader.end_element();
    }

    collection_dates(dates);
  }

  void handle_backup_message(Json.Reader reader)
  {
    reader.read_member("type");
    var type = reader.get_string_value();
    reader.end_member();

    var msgid = get_log_msgid(reader);

    if (msgid == "Repository.DoesNotExist" || msgid == "Repository.InvalidRepository") {
      disconnect_inst();

      // We need to notify upper layers that we have a first backup!
      is_full(true); // this will take over main loop to ask user for passphrase

      active_mode = BorgMode.INIT;
      restart_when_done = true;
      start_inst_for_mode.begin();
    }
    else if (type == "progress_percent")
      process_progress(reader);
  }

  void handle_message(BorgInstance? inst, Json.Reader reader)
  {
    if (process_common_log_messages(reader))
      return;

    switch (active_mode) {
    case DejaDup.ToolJob.Mode.BACKUP:
      handle_backup_message(reader);
      break;
    case DejaDup.ToolJob.Mode.LIST:
      process_list_item(reader);
      break;
    case DejaDup.ToolJob.Mode.STATUS:
      process_status(reader);
      break;
    }
  }

  void disconnect_inst()
  {
    // Disconnect signals and cancel borg instance
    if (inst != null) {
      inst.done.disconnect(handle_done);
      inst.message.disconnect(handle_message);
      inst.cancel();
      inst = null;
    }
  }

  async void start_inst_for_mode()
  {
    var has_password = encrypt_password != null && encrypt_password != "";

    // Add any mode-specific arguments
    var argv = new List<string>();
    switch (active_mode) {
    case BorgMode.INIT:
      argv.append("init");
      argv.append("--encryption=" + (has_password ? "repokey-blake2" : "none"));
      argv.append("--make-parent-dirs");
      argv.append("--progress");
      argv.append(get_remote(false));
      break;

    case DejaDup.ToolJob.Mode.BACKUP:
      argv.append("create");
      argv.append("--progress");
      argv.append("--comment");
      argv.append("%s %s".printf(Config.PACKAGE, Config.VERSION));
      add_include_excludes(ref argv);
      argv.append(get_remote());
      break;

    case DejaDup.ToolJob.Mode.LIST:
      argv.append("list");
      argv.append("--json-lines");
      argv.append(get_remote());
      break;

    case DejaDup.ToolJob.Mode.RESTORE:
      argv.append("extract");
      argv.append("--list");
      argv.append(get_remote());
      foreach (File i in restore_files) {
        var path = i.get_path();
        argv.append(path[1:path.length]); // skip leading slash
      }
      break;

    case DejaDup.ToolJob.Mode.STATUS:
      argv.append("list");
      argv.append("--json");
      argv.append(get_remote());
      break;

    default:
      warning("Unknown borg mode %d", active_mode);
      inst = null;
      done(true, false, null);
      return;
    }

    var envp = new List<string>();
    envp.append("BORG_PASSPHRASE=" + (has_password ? encrypt_password : ""));

    yield start_inst(argv, envp);
  }

  async void start_inst(List<string> argv, List<string> envp)
  {
    // Out with the old
    disconnect_inst();

    // And in with the new
    inst = new BorgInstance();
    inst.done.connect(handle_done);
    inst.message.connect(handle_message);

    yield inst.start(argv, envp);
  }
}

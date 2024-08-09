/* -*- Mode: Vala; indent-tabs-mode: nil; tab-width: 2 -*-
 *
 * SPDX-License-Identifier: GPL-3.0-or-later
 * SPDX-FileCopyrightText: Michael Terry
 */

using GLib;

internal class ResticInstance : ToolInstance
{
  public signal void message(string? msgid, Json.Reader reader);
  public signal void fatal_error(int code, string msg);

  // Custom codes
  public const int ERROR_BAD_PASSWORD = -1;
  public const int ERROR_OUT_OF_SPACE = -2;

  // Official restic codes
  public const int ERROR_GENERIC = 1;
  public const int ERROR_GO_RUNTIME = 2;
  public const int ERROR_INVALID_SOURCE_DATA = 3;
  public const int ERROR_NO_REPOSITORY = 10;
  public const int ERROR_ALREADY_LOCKED = 11;
  public const int ERROR_CANCELED = 130;

  string last_fatal_message = null;

  construct {
    exited.connect(handle_exit);
  }

  protected override string _name()
  {
    return "restic";
  }

  protected override void _send_error(Error e)
  {
    fatal_error(ERROR_GENERIC, e.message);
  }

  protected override bool _filter_env(string name)
  {
    // Just in case the user uses restic outside of deja-dup and
    // sets env vars for it - which has been reported by users.
    return !name.has_prefix("RESTIC_");
  }

  protected override bool _process_line(string stanza, string line) throws Error
  {
    if (line.has_prefix("Fatal: ")) {
      // Wait to signal this error out until we see the exit code
      last_fatal_message = line;
      return true;
    }

    // Most messages are dictionaries, but the snapshots command gives an array
    var is_stanza = (line.has_prefix("{") && line.has_suffix("}")) ||
                    (line.has_prefix("[") && line.has_suffix("]"));
    if (!is_stanza)
      return true;

    var parser = new Json.Parser.immutable_new();
    parser.load_from_data(stanza);

    var root = parser.get_root();
    var reader = new Json.Reader(root);

    string msgid = null;
    if (reader.read_member("message_type"))
      msgid = reader.get_string_value();
    reader.end_member();

    // Handle exit errors separately, because older versions may not yet
    // have a proper code for some errors, and we have to inspect the error
    // string to detect and assign a code.
    if (msgid == "exit_error")
      handle_exit_error(reader);
    else
      message(msgid, reader);

    return true;
  }

  void process_exit_error(int code, string message)
  {
    // Handle a few cases that aren't converted to a code yet
    // FIXME: need to fix these upstream to emit a json message instead
    if (message == "Fatal: wrong password or no key found" ||
        message == "Fatal: an empty password is not a password" ||
        message == "Fatal: Fatal: an empty password is not a password") {
      code = ERROR_BAD_PASSWORD;
    } else if (message.has_suffix(": no space left on device")) {
      // Restic behavior when low on space:
      // - If zero bytes are available, it can't create a lock file and errors out.
      //   (With a bare stdout message, so we don't detect and report the message.)
      // - If there isn't enough space for a chunk of data, it reports a fatal
      //   "no space left on device" error. Which we catch here. We can resume
      //   the backup from the last index written, once we free up some space.
      // - Although sometimes it instead jumps to 100% and sits there forever... 🤷
      // - If there isn't enough space to even prune (because it repacks some data),
      //   then... I'm not fully sure, it's hard to reproduce.
      code = ERROR_OUT_OF_SPACE;
    }

    // Strip leading prefix
    var user_message = message;
    if (user_message.has_prefix("Fatal: "))
      user_message = user_message.substring(7);

    fatal_error(code, user_message);
  }

  void handle_exit_error(Json.Reader reader)
  {
    reader.read_member("code");
    var code = (int32)reader.get_int_value();
    reader.end_member();

    reader.read_member("message");
    var message = reader.get_string_value();
    reader.end_member();

    last_fatal_message = null;
    process_exit_error(code, message);
  }

  void handle_exit(int code)
  {
    if (code == 0 || last_fatal_message == null)
      return;

    // This path is for old-school restic (<= 0.17),
    // which didn't have JSON output for exit errors
    process_exit_error(code, last_fatal_message);
  }
}

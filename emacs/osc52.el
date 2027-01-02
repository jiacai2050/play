;;; osc52.el --- osc52 support                                   -*- lexical-binding: t; -*-

;;; Initial code forked from:
;; https://chromium.googlesource.com/apps/libapps/+/HEAD/hterm/etc/osc52.el

(defcustom osc52-max-sequence 100000
  "Maximum length of the OSC 52 sequence.
The OSC 52 sequence requires a terminator byte.  Some terminals will ignore or
mistreat a terminated sequence that is longer than a certain size, usually to
protect users from runaway sequences.
This variable allows you to tweak the maximum number of bytes that will be sent
using the OSC 52 sequence.
If you select a region larger than this size, it won't be copied to your system
clipboard.  Since clipboard data is base 64 encoded, the actual number of
characters that can be copied is 1/3 of this value.")

(defun osc52-encode-utf8-base64 (string &rest base64-encode-args)
  "Encode STRING as utf8, convert to base64, and return the result.
BASE64-ENCODE-ARGS, if supplied, are passed as the second and later arguments to
`base64-encode-string'."
  (apply 'base64-encode-string
         (encode-coding-string string 'utf-8)
         base64-encode-args))

(defun osc52-in-tmux-p ()
  "Return non-nil if current frame is running inside tmux."
  (when-let* ((v (getenv "TMUX" (selected-frame))))
    (not (string-empty-p v))))

(defun osc52-in-screen-p ()
  "Return non-nil if current frame is running inside GNU screen."
  (when-let* ((v (getenv "STY" (selected-frame))))
    (not (string-empty-p v))))

(defun osc52-select-text (string &optional _replace _yank-handler)
  "Copy STRING to the system clipboard using OSC 52 in TUI frames.
Falls back to `gui-select-text' in graphical frames."
  (if (display-graphic-p)
      (gui-select-text string)
    (let* ((in-screen (osc52-in-screen-p))
           (in-tmux (osc52-in-tmux-p))
           (b64 (osc52-encode-utf8-base64 string (not in-screen)))
           (b64-length (length b64)))
      (if (<= b64-length osc52-max-sequence)
          (send-string-to-terminal
           (cond
            (in-tmux
             (concat "\ePtmux;\e\e]52;c;" b64 "\07\e\\"))
            (in-screen
             (concat "\eP\e]52;c;"
                     (replace-regexp-in-string "\n" "\e\\\\\eP" b64)
                     "\07\e\\"))
            (t
             (concat "\e]52;c;" b64 "\07"))))
        (message "Selection too long to send to terminal (%d > %d)"
                 b64-length osc52-max-sequence)))))

(defun osc52-set-cut-function ()
  "Initialize `interprogram-cut-function' to use OSC 52 in TUI frames."
  (setq interprogram-cut-function #'osc52-select-text))

(provide 'osc52)
;;; osc52.el ends here

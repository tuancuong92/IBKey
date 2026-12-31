/*
 * SPDX-License-Identifier: GPL-2.0-or-later
 *
 * Vietnamese typing. Create one session per text field and use it from one
 * thread at a time. Sessions are independent of each other.
 *
 * After every call, first insert the committed text, if any, replacing the
 * marked text. Then show the preedit as marked text.
 */
#ifndef IBKEY_H
#define IBKEY_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

typedef struct ibk_session ibk_session;

typedef enum ibk_method {
    IBK_TELEX = 0,
    /* w only adds a hook or a breve, brackets are ordinary symbols. */
    IBK_SIMPLE_TELEX = 1,
} ibk_method;

typedef struct ibk_config {
    /* A ibk_method. Other values mean IBK_TELEX. */
    uint32_t method;
    /* Write oà, uý instead of òa, úy. */
    bool modern_style;
    /* Allow marks to be typed after the end of the syllable. */
    bool free_marking;
    /* Leave words alone which cannot be Vietnamese. */
    bool check_syllable;
} ibk_config;

/* UTF-8 without a terminating NUL. Valid until the next call that takes the
 * same session. Never NULL. */
typedef struct ibk_text {
    const uint8_t *data;
    size_t len;
} ibk_text;

typedef struct ibk_response {
    /* If false, the application should handle the key after `commit`. */
    bool consumed;
    ibk_text commit;
    ibk_text preedit;
} ibk_response;

ibk_config ibk_default_config(void);

ibk_session *ibk_session_new(ibk_config config);
/* NULL is ignored. The other functions require a valid session. */
void ibk_session_free(ibk_session *session);

/* Commits the current word and changes the settings. */
ibk_response ibk_session_set_config(ibk_session *session, ibk_config config);

/* A key which types a character, given as a Unicode code point after applying
 * Shift and Caps Lock. Call ibk_session_finish for shortcuts, Return, Tab,
 * Escape and arrow keys. */
ibk_response ibk_session_key(ibk_session *session, uint32_t character,
                           bool caps_lock);
ibk_response ibk_session_backspace(ibk_session *session);

/* Commits the current word: other keys, focus or cursor changes. */
ibk_response ibk_session_finish(ibk_session *session);

#ifdef __cplusplus
}
#endif

#endif

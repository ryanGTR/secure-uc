package com.example.security; // change to your own test package

import java.lang.annotation.ElementType;
import java.lang.annotation.Retention;
import java.lang.annotation.RetentionPolicy;
import java.lang.annotation.Target;

/**
 * Links a negative test to approved security requirements in
 * .dev/specs/&lt;uc&gt;/security.json (checked by .secure-uc/sec-check.py).
 * Kept apart from @SpecCase so spec-check stays about functional cases.
 */
@Retention(RetentionPolicy.RUNTIME)
@Target(ElementType.METHOD)
public @interface SecReq {
    String[] value();
}

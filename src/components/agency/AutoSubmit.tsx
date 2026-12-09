"use client";

import type { ComponentProps } from "react";

// A select or checkbox that saves its form as soon as it changes. The form
// still has a Save button for keyboard and no-JavaScript use.
export function AutoSubmitSelect(props: ComponentProps<"select">) {
  return <select {...props} onChange={(e) => e.currentTarget.form?.requestSubmit()} />;
}

export function AutoSubmitCheckbox(props: Omit<ComponentProps<"input">, "type">) {
  return <input {...props} type="checkbox" onChange={(e) => e.currentTarget.form?.requestSubmit()} />;
}

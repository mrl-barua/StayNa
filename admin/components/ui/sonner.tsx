"use client";

import { Toaster as Sonner } from "sonner";

export function Toaster() {
  return (
    <Sonner
      position="top-center"
      toastOptions={{
        classNames: {
          toast:
            "group rounded-md border bg-card text-card-foreground shadow-md",
          description: "text-muted-foreground",
        },
      }}
    />
  );
}

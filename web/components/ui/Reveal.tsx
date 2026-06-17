"use client";

import * as React from "react";
import { motion, useReducedMotion } from "framer-motion";

interface RevealProps {
  children: React.ReactNode;
  className?: string;
  delay?: number;
  y?: number;
  id?: string;
}

/**
 * Gentle fade-and-rise entrance. Animates on mount (not gated on scroll) so content
 * is never stuck invisible — robust for static captures, slow JS, and link previews —
 * while still giving the page a soft, staggered Japandi entrance. Respects reduced motion.
 */
export function Reveal({ children, className, delay = 0, y = 18, id }: RevealProps) {
  const reduce = useReducedMotion();

  if (reduce) {
    return (
      <div className={className} id={id}>
        {children}
      </div>
    );
  }

  return (
    <motion.div
      id={id}
      className={className}
      initial={{ opacity: 0, y }}
      animate={{ opacity: 1, y: 0 }}
      transition={{ duration: 0.7, delay, ease: [0.22, 1, 0.36, 1] }}
    >
      {children}
    </motion.div>
  );
}

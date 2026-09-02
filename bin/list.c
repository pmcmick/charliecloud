/* Copyright © Charliecloud contributors. */

#define _GNU_SOURCE
#include "config.h"

#include <string.h>

#include "all.h"


/** Functions **/

/** Append a copy of an element to a list.

    @param ar[in,out]  Address of the array to append to. This array must be
                       on the heap, and it may be copied to a new, larger heap
                       array if more space is needed, in which case @c *ar is
                       set to point to the new array. Can be `NULL` to create
                       a new array containing only @p new.

    @param new[in]     Address of the element to append.

    @param size[in]    Size of one list element in bytes.

    Implementation note: We could round up the new size to the next power of
    two for allocation purposes, which would reduce the number of realloc()
    that actually change the size. However, many allocators do this type of
    thing internally already, and that seems a better place for it.

    > ![NOTE]
    >
    > @p ar must be type-cast because C cannot automatically convert to/from
    > double pointer to void. Using `void **` as we do relies on all pointers
    > having the same representation, which is true on most modern machines
    > but not guaranteed by the C standard [1].
    >
    > We could return a pointer to the (possibly new) array instead of using
    > an out parameter, which would avoid the double pointer and associated
    > non-portability but make it easy for callers to create dangling
    > pointers, i.e., after `a = list_append(b, ...)`, `b` will be invalid.
    > The concern here is not memory leaks but rather that `b` points to an
    > invalid buffer that likely *looks* valid.

    > ![WARNING]
    >
    > If list elements are themselves pointers, it is easy to mis-count
    > (de)reference operations and thus create a hard-to-debug junk list. For
    > example, consider this (correct) case:
    >
    >   char s[] = "skibidi";
    >   char **list = NULL;
    >   list_append((void **)&list, &s, sizeof(char *));
    >
    > This code maintains a array of strings, which in C means an array of
    > pointers to `char`. That is, on a 64-bit machine, `list` is an array of
    > 8-byte items, each of which is a pointer to `char`. Here, because we
    > want to append the pointer `s` *itself* to `list`, we must pass the
    > *address of* that pointer, i.e. `&s`. On ARM64, a hex memory view of
    > `list` might then look something like:
    >
    >   78 56 34 12 ff 7f 00 00  00 00 00 00 00 00 00 00
    >
    > Here, the first 8 bytes are a stack address (0x00007fff12345678 in
    > little-endian) and the second is the terminating zero.
    >
    > Consider, however, this subtly incorrect variation:
    >
    >   list_append((void **)&list, s, sizeof(char *));
    >
    > Here, instead of appending the address of `s` like we wanted, this
    > appends the *contents* of the string instead. Unfortunately, because
    > `s` is itself a pointer, the line builds fine and runs without error,
    > but the results are incorrect (as is common with memory handling bugs).
    > An ARM64 hex memory view might look like:
    >
    >   73 6b 69 62 69 64 69 00  00 00 00 00 00 00 00 00
    >
    > Note that the first 8 bytes have the odor of ASCII characters rather
    > than a stack (0x7fff ...) or heap (0x5555 ...) pointer.

    [1]: https://c-faq.com/ptrs/genericpp.html */
void list_append(void **ar, void *new, size_t size)
{
   size_t ct;
   T__ (new != NULL);

   ct = list_count(*ar, size);
   *ar = realloc_ch(*ar, (ct + 2) * size, true);
   memcpy((char *)*ar + ct * size, new, size);
   memset((char *)*ar + (ct + 1) * size, 0, size);
}

/** Copy the contents of list @p src onto the end of @p dst.

    If @p src is NULL, this is a no-op; specifically, if @p dst is NULL, it
    remains NULL rather than becoming an allocated list with zero items. */
void list_cat(void **dst, void *src, size_t size)
{
   size_t ct_dst, ct_src;

   if (src == NULL)
      return;

   ct_dst = list_count(*dst, size);
   ct_src = list_count(src, size);
   *dst = realloc_ch(*dst, (ct_dst+ct_src+1)*size, true);
   memcpy(*dst + ct_dst*size, src, ct_src*size);  // append src (no overlap)
   memset(*dst + (ct_dst+ct_src)*size, 0, size);  // set new terminator
}

/** Copy a list.

      @param src   List to copy.

      @param size  Size of items in the lists.

    @returns a shallow copy of @p src, i.e., if the contents of @p is
    pointers, the buffers they point to are shared with the original list. */
void *list_copy(void *src, size_t size)
{
   void *dst = NULL;
   list_cat(&dst, src, size);
   return dst;
}

/* Return the number of elements of size size in list *ar, not including the
   terminating zero element. */
size_t list_count(void *ar, size_t size)
{
   size_t ct;

   if (ar == NULL)
      return 0;

   for (ct = 0; !buf_zero_p((char *)ar + ct*size, size); ct++)
      ;
   return ct;
}

/** Remove duplicates from the list of strings (i.e., @c "char *") @p ar.

    Strings are considered equal if they have the same content, i.e. we’re not
    checking pointer values.

    The list may be re-ordered arbitrarily.

    Removal is done in-place and the array is not resized, so it may be
    (harmlessly) too large after this function. */
void list_dedup_strings(char **ar)
{
   int i, imax;

   // Ensure we have at least one element in the array, i.e. both ar[0] and
   // ar[1] must be valid, though the latter might be NULL.
   if (ar == NULL || ar[0] == NULL)
      return;

   // Algorithm: Iterate upward through the array. For each string, compare it
   // to all other strings later in the array. If there is a duplicate,
   // replace that duplicate with an arbitrary later element and shorten the
   // array by one.
   i = 0;
   imax = list_count(ar, sizeof(ar[0])) - 1;
   while (i < imax) {
      bool dup_found = false;
      for (int j = i+1; j < imax; j++)
         if (streq(ar[i], ar[j])) {
            dup_found = true;
            ar[j] = ar[imax];   // replace ar[j] with last element
            ar[imax--] = NULL;  // shorten array
            break;
         }
      if (!dup_found)
         i++;                   // ar[i] unique, go to next
   }
}

/** Parse elements from a file into a list using LV (length-value) format.
    Read the length value in big-endian form consistently across CPU
    architectures.

   <4-byte magic number> denotes the start of the file
   <4-byte length of the argument>
   <argument of that many bytes>
   ... repeated

   @param path  Path to file.

   @returns List of argument strings, or an empty list if the file does not
   exist. Exit fatally on errors. */
char **list_from_file(const char *path)
{
   FILE *fp;
   size_t n;
   char **args = list_new(0, sizeof(char *));
   uint32_t len;
   char len_buf[4];
   char magic[4]; // 4 bytes not a string
   char expected_magic[4] = {'a', 'n', 'g', 'i'};
   fp = fopen(path, "rb");
   if (fp == NULL) {
      if (errno == ENOENT)
         return list_new(0, sizeof(char *));  // no file
      FATAL (errno, "can't open: %s", path);
   }

   // Read magic 4-byte token from start of file
   Tfe(fread(magic, 1, 4, fp) == 4,
   "file is too short to have a magic number: %s", path);
   Tfe (memcmp(magic, expected_magic, 4) == 0,
   "file magic expected: %x%x%x%x; actual: %x%x%x%x",
   expected_magic[0], expected_magic[1], expected_magic[2], expected_magic[3],
   magic[0], magic[1], magic[2], magic[3]);

   while ((n = fread(len_buf, 1, 4, fp)) != 0) {
      Tfe(n == 4, "file was truncated or corrupt: %s", path);
      len = (uint32_t) len_buf[0] << 24 | (uint32_t) len_buf[1] << 16 |
            (uint32_t) len_buf[2] << 8  | (uint32_t) len_buf[3];
      char *arg = malloc_ch(len+1, 0);
      Tfe(fread(arg, 1, len, fp) == len, "corrupt argument data: %s", path);
      arg[len] = '\0';
      list_append((void**)&args, &arg, sizeof(char*));
   }
   fclose(fp);
   return args;
}

/* Return a pointer to a new, empty zero-terminated array containing elements
   of size size, with room for ct elements without re-allocation. The latter
   allows to pre-allocate an arbitrary number of slots in the list, which can
   then be filled directly without testing the list’s length for each one.
   (The list is completely filled with zeros, so every position has a
   terminator after it.) */
void *list_new(size_t ct, size_t size)
{
   T__ (size > 0);
   return malloc_zeroed((ct+1) * size, true);
}

/** Split string on colons, ignoring empty first/last items.

       @param str   String to split.

       @returns
       Newly-allocated list of items, with each item also in a newly allocated
       buffer.

    This function is designed to split colon-separated path variables, `$PATH`
    being the most well-known example, in a safe way.

    @note
    Unlike most shells, and unlike `list_new_delim()`: Empty items, including
    at the beginning and end of the string, are ignored rather than being
    converted to “.”. */
void *list_new_colon(const char *str)
{
   char **src = list_new_delim(':', str);
   char **new = list_new(list_count(src, sizeof(char *)), sizeof(char *));

   for (int i = 0, j = 0; src[i] != NULL; i++) {
      if (strlen(src[i]) != 0)
         new[j++] = src[i];
   }

   return new;
}


/** Split string on a delimiter.

       @param delim  Delimiter separating components. This is a single byte,
                     not multiple deliminters in a string like @c strtok(3).

       @param str    String to split.

       @returns
       Newly-allocated list of items, with each item also in a newly allocated
       buffer. If @p str is the empty string, the result is a list of one
       item, the empty list; if @p is NULL, the result is an empty list.

    Like @c strtok(3), any sequence of delimiters is the same as a single
    delimiter.

    @note
    This function is not fast, in fact $O(n^2)$ in the number of components,
    because for each new component it it both calls @c realloc_ch() and counts
    the length of the component list so far. This wastes cycles and memory but
    simplifies the implementation. Optimization can happen later if needed.

    @warning
    Unlike @c strtok(3), delimiters at the beginning or end of a string cause
    an empty string in the list at that position. */
void *list_new_delim(char delim, const char *str)
{
   char **list = list_new(1, sizeof(char *));
   char *byte;  // byte we are currently examining

   // The only way to return an empty list is if str is NULL. At this point
   // the list has room for one item but is empty.
   if (str == NULL)
      return list;

   // Get a writeable copy. We’ll replace delimiters with zeroes, so all the
   // items actually live in the same buffer.
   byte = strdup_ch(str);

   // Put the first item on the list. If str was empty, this single item is
   // already terminated, is the empty string, and the rest of the function is
   // a no-op.
   list[0] = byte;

   // Walk through the writeable copy byte-by-byte.
   while (*byte != '\0') {
      if (*byte != delim) {
         // Still in the current item, so just advance by one byte.
         byte++;
      } else {
         // Found a delimiter, so we are done with the current item. We
         // already put is on the list, but it needs to be terminated.
         *byte++ = '\0';
         // Advance past any extra delmiters.
         while (*byte == delim)
            byte++;
         // We are now looking at the next item, so put it on the list. If
         // there are no more delimiters, it’s already terminated by the
         // terminator in the input string, which causes the loop to end. If
         // *byte is already pointing at that terminator, that’s how we get a
         // trailing empty string.
         list_append((void **)&list, &byte, sizeof(char *));
      }
   }

   return list;
}

/** Join list of strings with delimiter.

    @param list   Null-terminated array of strings, i.e. pointers to `char`.

    @param delim  Delimiter to use when joining.

    @returns newly-allocated string containing all strings in @p list
    concatenated with @p delim between them. If @p list is empty, return the
    empty string. */
char *list_stringify(void *list, char delim)
{
   char **strs = list;    // typeify
   size_t delim_ct = -1;  // number of delimiters needed
   size_t byte_ct = 0;    // bytes needed by strings (not incl. delimiters)
   char *next, *ret;

   // Return early if list is empty.
   if (strs[0] == NULL)
      return strdup_ch("");

   // Count how much memory we need.
   for (int i = 0; strs[i] != NULL; i++) {
      delim_ct++;
      byte_ct += strlen(strs[i]);
   }

   // Build the output string.
   ret = malloc_ch(delim_ct + byte_ct + 1, false);
   next = ret;
   for (int i = 0; strs[i] != NULL; i++) {
      if (i > 0) {
         *next++ = delim;
      }
      next = stpcpy(next, strs[i]);
   }
   T__ (ret[delim_ct + byte_ct] == '\0');

   // Done.
   return ret;
}

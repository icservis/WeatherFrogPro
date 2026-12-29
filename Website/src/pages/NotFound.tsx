import { Footer } from "../components/Footer";
import { Frog } from "../components/Frog";
import { Header } from "../components/Header";
import { FixedSky } from "../components/Sky";
import { content } from "../content";
import { LANGS, SKY_OF, pathFor, type Lang } from "../lib/site";

/** One page for both languages, because a static host knows only one. */
export function NotFound({ lang }: { lang: Lang }) {
  return (
    <div className="flex min-h-svh flex-col">
      <Header lang={lang} page="notFound" />
      <div className="relative flex grow flex-col pt-19 text-words [--focus:var(--words)] md:pt-20">
        <div className="absolute inset-0 -bottom-12">
          <FixedSky sky={SKY_OF.notFound} isStill />
        </div>
        <main className="page relative grid grow content-center gap-x-20 gap-y-14 pt-14 pb-40 md:grid-cols-2 md:pb-52">
          {LANGS.map((other) => {
            const { title, text, back } = content[other].notFound;
            const Title = other === lang ? "h1" : "h2";
            return (
              <div key={other} lang={other}>
                <Title className="text-[clamp(2.1rem,4.6vw,3.6rem)]">{title}</Title>
                <p className="mt-4">{text}</p>
                <a href={pathFor("home", other)} className="button mt-7 bg-white! text-[#10201f]!">
                  {back}
                </a>
              </div>
            );
          })}
        </main>
      </div>
      <div className="sheet pt-10">
        <Frog className="on-edge left-1/2 w-[17.5rem] -translate-x-1/2 md:w-[26rem]" />
        <Footer lang={lang} page="notFound" />
      </div>
    </div>
  );
}
